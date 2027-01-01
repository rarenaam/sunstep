extends RefCounted

## Geometry queries and collision-checked ledge routes, independent of input and skill state.
const MAX_WALL_Y := 0.135
const MIN_TOP_Y := 0.94
const SAMPLES := 12

var climbing := false
var vaulting := false
var fraction := 0.0
var heading := Vector3.ZERO
var exit_speed := 0.0
var wall_rid := RID()
var _start := Vector3.ZERO
var _finish := Vector3.ZERO
var _duration := 0.0
var _rim_y := 0.0
var _approach := 0.0
var _body: CharacterBody3D
var _tuning: MovementTuning
var _ray := PhysicsRayQueryParameters3D.new()

func configure(body: CharacterBody3D, tuning: MovementTuning) -> void:
	_body = body
	_tuning = tuning
	_ray.collision_mask = 1 | WorldKit.SMALL
	_ray.exclude = [body.get_rid()]

func clear() -> void:
	climbing = false
	fraction = 0.0

func _cast(origin: Vector3, end: Vector3) -> Dictionary:
	_ray.from = origin
	_ray.to = end
	return _body.get_world_3d().direct_space_state.intersect_ray(_ray)

func _top(point: Vector3, min_y: float, max_y: float) -> Dictionary:
	point.y = max_y
	var hit := _cast(point, Vector3(point.x, min_y, point.z))
	if hit.is_empty() or hit.normal.y < MIN_TOP_Y:
		return {}
	return hit

func _face(origin: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var hit := _cast(origin, origin + direction * reach)
	if hit.is_empty() or absf(hit.normal.y) > MAX_WALL_Y:
		return {}
	if not hit.collider is StaticBody3D:
		return {}
	return hit

func wall(direction: Vector3, running: bool) -> Vector3:
	var origin := _body.global_position + Vector3.UP * 0.73
	var hit := _face(origin, direction, _tuning.wall_reach)
	if hit.is_empty():
		return Vector3.ZERO
	var normal: Vector3 = hit.normal
	if -normal.dot(direction) < 0.74:
		return Vector3.ZERO
	if running:
		# Two rays reject low railings, posts and short pieces at the end of a wall.
		var ahead := _body.velocity.slide(normal)
		ahead.y = 0
		var second := _face(origin + Vector3.UP * 0.58 + ahead.normalized() * 0.34, direction, _tuning.wall_reach)
		if second.is_empty() or normal.dot(second.normal) < 0.96:
			return Vector3.ZERO
	wall_rid = hit.rid
	normal.y = 0.0
	return normal.normalized()

func plan(direction: Vector3, speed: float, agility: float, grounded: bool, wants_jump: bool) -> bool:
	var start := _body.global_position
	var automatic := grounded and not wants_jump
	var reach := _tuning.vault_reach if automatic else _tuning.mantle_reach
	var probe_y := _tuning.vault_min_height - 0.06
	var face := _face(start + Vector3.UP * probe_y, direction, reach)
	if face.is_empty():
		# Open railings can leave the knee ray clear even though the handrail
		# blocks the capsule. Probe the reachable portion of the front face.
		probe_y = lerpf(_tuning.vault_min_height, _tuning.vault_max_height, 0.45)
		face = _face(start + Vector3.UP * probe_y, direction, reach)
	if face.is_empty() or -direction.dot(face.normal) < _tuning.ledge_alignment:
		return false

	var front: Vector3 = face.position
	var rim := _top(front + direction * 0.14, start.y + probe_y, start.y + _tuning.mantle_max_height)
	if rim.is_empty():
		return false
	var top_y: float = rim.position.y
	var rise := top_y - start.y
	var landing := {}
	if automatic:
		if rise < _tuning.vault_min_height or rise > _tuning.vault_max_height:
			return false
		# The far side must drop away again, with a walkable spot for both feet.
		var edge := front + direction * _tuning.vault_max_depth
		var downhill := start.y - _tuning.vault_max_drop
		var beyond := _top(edge, downhill, top_y + 0.08)
		if beyond.is_empty() or beyond.position.y > start.y + 0.21:
			return false
		landing = _top(edge + direction * (_tuning.radius + 0.23), downhill, top_y + 0.18)
		if landing.is_empty() or absf(landing.position.y - beyond.position.y) > 0.24:
			return false
	else:
		var min_height := _tuning.vault_max_height if grounded else _tuning.mantle_air_min_height
		if rise < min_height:
			return false
		landing = _top(front + direction * (_tuning.radius + 0.25), top_y - 0.14, top_y + 0.14)
		if landing.is_empty():
			return false

	var feet: Vector3 = landing.position
	var across := direction.cross(Vector3.UP) * _tuning.radius * 0.64
	for support in [feet - across, feet + across, feet + direction * _tuning.radius * 0.72]:
		if _top(support, feet.y - 0.11, feet.y + 0.11).is_empty():
			return false

	vaulting = automatic
	heading = direction
	_start = start
	_finish = feet + Vector3.UP * 0.03
	_rim_y = maxf(top_y, feet.y) + (0.13 if vaulting else 0.09)
	_approach = maxf(0.0, direction.dot(front - start) - _tuning.radius - 0.075)
	if vaulting:
		var speed_factor := clampf(_tuning.run_speed / maxf(speed, 0.1), 0.79, 1.15)
		_duration = _tuning.vault_duration * speed_factor
		exit_speed = speed * 0.97
	else:
		_duration = _tuning.mantle_duration * clampf(rise / 1.5, 0.74, 1.14)
		exit_speed = clampf(speed * 0.58, 1.5, _tuning.run_speed)
	_duration = maxf(0.24, _duration / agility)
	if not _route_clear():
		return false
	fraction = 0.0
	climbing = true
	return true

func _point(t: float) -> Vector3:
	var lift_ends := 0.34 if vaulting else 0.56
	var rise := smoothstep(0.0, lift_ends, t)
	var cross := smoothstep(lift_ends * 0.86, 0.75 if vaulting else 0.97, t)
	var descend := smoothstep(0.74, 1.0, t)
	var point := (_start + heading * (_approach * rise)).lerp(_finish, cross)
	point.y = lerpf(lerpf(_start.y, _rim_y, rise), _finish.y, descend)
	return point

func _route_clear() -> bool:
	# A ray alone misses overhangs and neighboring geometry. Sweep the actual body.
	var cursor := _body.global_transform
	for i in range(1, SAMPLES + 1):
		var next := _point(float(i) / SAMPLES)
		if _body.test_move(cursor, next - cursor.origin):
			return false
		cursor.origin = next
	return true

func advance(delta: float) -> bool:
	fraction = minf(1.0, fraction + delta / _duration)
	var target := _point(fraction)
	# Re-sweep every step so an obstruction entering a planned path safely cancels it.
	var collision := _body.move_and_collide(target - _body.global_position)
	var blocked := collision != null and _body.global_position.distance_squared_to(target) > 0.0001
	if blocked or fraction >= 1.0:
		climbing = false
	return not blocked
