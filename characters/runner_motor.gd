class_name RunnerMotor
extends CharacterBody3D

signal jumped
signal landed(impact: float)
signal touched_down(impact: float)
signal slide_started
signal slide_ended
signal parkour_action(id: String)
signal traversal_started(id: String)
signal repositioned
## A jump straight out of a landing. The number counts hops in a row.
signal hopped(chain: int)
## From air to water with this speed, and out of it again.
signal dipped(speed: float)
signal surfaced

enum Mode { GROUND, AIR, CROUCH, SLIDE, LOW_CLEARANCE, VAULT, MANTLE, WALL_RUN, DASH, SWIM }

const TRAVERSAL := preload("res://characters/traversal_probe.gd")

@export var tuning: MovementTuning
@onready var stamina: RunnerStamina = $Stamina
@onready var stance: RunnerStance = $Stance

var progression: Node
var mode := Mode.GROUND
var sprinting := false
var ground_speed := 0.0
var slide_left := 0.0
var dash_cooldown_left := 0.0
var travel_heading := Vector3.FORWARD
## Where the runner wants to go, also when something is in the way.
var wish := Vector3.ZERO
var wall_tilt := 0.0
var aerial_move := ""
var last_takeoff_speed := 0.0
## The mark carries the runner instead of letting go.
var floating := false
## Something else moves the runner, such as a rift.
var carried := false
## Free flight, for the developer tools.
var flying := false
## The runner is made of light and flies: see AstralForm. Null without it.
var form: MagicForm
var hops := 0
## How much a swing slows down, from 0 to 1.
var burden := 1.0
## How much faster everything goes for a while.
var fleet := 1.0
## Abilities that a place lends, without teaching them.
var lent: Array[String] = []
## How far the feet are below the surface of the water.
var submerged := 0.0

var _ledge := TRAVERSAL.new()
var _jump_buffer := 0.0
var _coyote := 0.0
var _airborne_time := 0.0
var _slide_recovery := 0.0
var _slide_boost := false
var _dash_left := 0.0
var _dash_direction := Vector3.ZERO
var _dash_air := false
var _wall_elapsed := 0.0
var _wall_normal := Vector3.ZERO
var _wall_locked := false
var _jumped_walls: Array[RID] = []
var _wall_jump_left := 0.0
var _double_used := false
var _air_dash_used := false
var _float_left := 0.0
var _probe_left := 0.0
var _landing_drag := 0.0
var _grace := 0.0
var _slide_buffer := 0.0
var _leap_left := 0.0

func _ready() -> void:
	if tuning == null:
		tuning = MovementTuning.new()
	floor_max_angle = deg_to_rad(tuning.max_slope_degrees)
	floor_snap_length = tuning.floor_snap
	floor_constant_speed = true
	floor_stop_on_slope = true
	stance.configure(self, $Capsule, tuning)
	_ledge.configure(self, tuning)

func simulate(command: MoveCommand, delta: float) -> void:
	wish = command.direction
	_feel_water()
	if carried:
		return
	if flying:
		_fly(command, delta)
		return
	if form != null:
		_soar(command, delta)
		return
	_tick_timers(command, delta)
	floating = false
	if _ledge.climbing:
		_advance_climb(command, delta)
		return
	if _dash_left > 0.0:
		_advance_dash(command, delta)
		return
	if _afloat():
		_swim(command, delta)
		return
	if mode == Mode.SWIM:
		_stand_up()

	var grounded := is_on_floor()
	var planar := Vector3(velocity.x, 0.0, velocity.z)
	_coyote = tuning.coyote_seconds if grounded else maxf(0.0, _coyote - delta)
	if command.toggle_crouch:
		stance.requested_crouch = not stance.requested_crouch
	if slide_left <= 0.0:
		stance.settle()

	if _begin_dash(command, grounded, planar):
		_advance_dash(command, delta)
		return
	if _try_ledge(command, grounded, planar):
		_advance_climb(command, delta)
		return

	var launched := _try_jump(command, grounded, planar)
	if not launched and _wall_run(command, grounded, planar, delta):
		return

	sprinting = (
		command.sprint and not command.walk and grounded and not launched
		and stance.kind == RunnerStance.Kind.STAND and slide_left <= 0.0
		and command.direction.length_squared() > 0.1 and stamina.can_sprint()
		and velocity.y <= 0.0
	)
	if not launched:
		_apply_gravity(grounded, delta)
		_levitate(command, grounded, delta)
		_begin_slide(command, planar, grounded)

	if slide_left > 0.0:
		planar = _slide_velocity(planar, command.direction, grounded, delta)
	elif not launched and _wall_jump_left <= 0.0:
		planar = _drive_velocity(planar, command, grounded, delta)
	elif launched:
		planar = Vector3(velocity.x, 0.0, velocity.z)

	velocity.x = planar.x
	velocity.z = planar.z
	_move_with_contacts(grounded, delta)
	grounded = is_on_floor()

	if slide_left > 0.0:
		slide_left -= delta
		if slide_left <= 0.0 or not grounded or ground_speed < tuning.slide_exit_speed:
			_finish_slide()
	sprinting = sprinting and grounded and ground_speed > tuning.walk_speed * 0.7
	stamina.tick(delta, sprinting, command.sprint)
	_update_mode(grounded)

func _feel_water() -> void:
	var before := submerged
	submerged = WaterMap.depth(global_position)
	if before <= 0.0 and submerged > 0.0:
		dipped.emit(maxf(0.0, -velocity.y))
	elif before > 0.0 and submerged <= 0.0:
		surfaced.emit()

## From 0 on dry land to 1 with water up to the chest.
func wading() -> float:
	return smoothstep(0.12, 1.15, submerged)

func _afloat() -> bool:
	if submerged <= 0.0 or _leap_left > 0.0:
		return false
	if mode == Mode.SWIM:
		return submerged > tuning.float_depth - (0.16 if is_on_floor() else 0.5)
	# Whoever falls in starts to swim halfway, whoever walks in when it gets too deep.
	if not is_on_floor() and velocity.y < 2.0 and submerged > 1.05:
		return WaterMap.column(Vector2(global_position.x, global_position.z)) > tuning.float_depth
	return submerged > tuning.float_depth

## Floats with the head above the water. Ctrl dives, Space comes up, and below
## the surface the runner goes where the camera looks.
func _swim(command: MoveCommand, delta: float) -> void:
	if mode != Mode.SWIM:
		_finish_slide()
		_finish_wall()
		_reset_air_actions()
		stance.requested_crouch = false
		floor_snap_length = 0.0
		hops = 0
		mode = Mode.SWIM
	_coyote = 0.0
	_airborne_time = 0.0
	_landing_drag = 0.0
	var top := submerged < tuning.float_depth + 0.22
	if top and not command.holding_slide:
		if _try_ledge(command, false, Vector3(velocity.x, 0.0, velocity.z)):
			floor_snap_length = tuning.floor_snap
			_advance_climb(command, delta)
			return
		if _jump_buffer > 0.0 and stance.can_fit(RunnerStance.Kind.STAND):
			_leap()
			return
	# A diver lies flat and fits below more than somebody who floats.
	var flat := submerged > tuning.float_depth + 0.45
	if flat and stance.kind != RunnerStance.Kind.SLIDE:
		stance.apply(RunnerStance.Kind.SLIDE)
	elif not flat and stance.kind != RunnerStance.Kind.STAND and stance.can_fit(RunnerStance.Kind.STAND):
		stance.apply(RunnerStance.Kind.STAND)

	var input := command.direction.limit_length()
	sprinting = command.sprint and not command.walk and input.length_squared() > 0.1 and stamina.can_sprint()
	var speed := (tuning.swim_sprint if sprinting else tuning.swim_speed) * _factor("speed") * burden * (0.5 if command.walk else 1.0)
	var target := input * speed
	if submerged > tuning.float_depth + 0.35:
		if command.flight.length_squared() > 0.01:
			# A camera that looks down a little still swims straight on.
			var steep := signf(command.flight.y) * maxf(0.0, absf(command.flight.y) - 0.26) / 0.74
			target = Vector3(input.x, steep, input.z).limit_length() * speed
		if target.y >= 0.0 and target.length() < speed * 0.3:
			target.y = tuning.buoyancy
	elif not command.holding_slide:
		target.y = clampf((submerged - tuning.float_depth) * 5.0, -2.6, 2.6)
	if command.holding_slide:
		target.y = -tuning.dive_speed
	elif command.holding_jump and not top:
		target.y = tuning.dive_speed
	var response := tuning.swim_response * (1.6 if target.is_zero_approx() else 1.0)
	velocity.x = lerpf(velocity.x, target.x, 1.0 - exp(-response * delta))
	velocity.z = lerpf(velocity.z, target.z, 1.0 - exp(-response * delta))
	velocity.y = lerpf(velocity.y, target.y, 1.0 - exp(-5.5 * delta))
	move_and_slide()
	var real := get_real_velocity()
	ground_speed = Vector2(real.x, real.z).length()
	if ground_speed > 0.35:
		travel_heading = Vector3(real.x, 0.0, real.z).normalized()
	stamina.tick(delta, sprinting and ground_speed > 1.0, command.sprint)

## Out of the water with a kick, high enough for a stone or a bank.
func _leap() -> void:
	_leap_left = 0.34
	_stand_up()
	velocity.y = tuning.leap_speed
	_jump_buffer = 0.0
	aerial_move = ""
	mode = Mode.AIR
	jumped.emit()

func _stand_up() -> void:
	floor_snap_length = tuning.floor_snap
	stance.settle()
	mode = Mode.GROUND if is_on_floor() else Mode.AIR

## Goes where the camera looks. Space climbs, Ctrl sinks and Shift is faster.
func _fly(command: MoveCommand, delta: float) -> void:
	var way := command.flight
	way.y += float(command.holding_jump) - float(command.holding_slide)
	var speed := tuning.fly_speed * (tuning.fly_boost if command.sprint else 1.0)
	velocity = velocity.lerp(way.limit_length() * speed, 1.0 - exp(-tuning.fly_response * delta))
	move_and_slide()
	ground_speed = Vector2(velocity.x, velocity.z).length()
	if ground_speed > 0.35:
		travel_heading = Vector3(velocity.x, 0.0, velocity.z).normalized()
	mode = Mode.AIR

## The Astral Form: goes where the camera looks, close to the ground as well,
## and a dash is a leap through the air.
func _soar(command: MoveCommand, delta: float) -> void:
	_tick_timers(command, delta)
	_jump_buffer = 0.0
	var way := command.flight
	way.y += float(command.holding_jump) - float(command.holding_slide)
	way = way.limit_length()
	if command.dash and dash_cooldown_left <= 0.0:
		_dash_direction = way.normalized() if way.length() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, atan2(-travel_heading.x, -travel_heading.z))
		_dash_left = tuning.dash_seconds
		dash_cooldown_left = tuning.dash_cooldown / (fleet * fleet)
		traversal_started.emit("dash")
	if _dash_left > 0.0:
		_dash_left -= delta
		velocity = _dash_direction * (form.dash_speed if _dash_left > 0.0 else form.flight_speed * form.flight_boost)
	else:
		var speed := form.flight_speed * (form.flight_boost if command.sprint else 1.0)
		velocity = velocity.lerp(way * speed, 1.0 - exp(-form.flight_response * delta))
	# Nobody made of light walks: the ground gently pushes back.
	var room := _room_below(form.hover)
	if room < form.hover and not command.holding_slide:
		velocity.y = maxf(velocity.y, (form.hover - room) * 7.0)
	move_and_slide()
	var real := get_real_velocity()
	ground_speed = Vector2(real.x, real.z).length()
	if ground_speed > 0.35:
		travel_heading = Vector3(real.x, 0.0, real.z).normalized()
	stamina.tick(delta, false, false)
	_airborne_time = 0.0
	mode = Mode.DASH if _dash_left > 0.0 else Mode.AIR

func _room_below(depth: float) -> float:
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.3, global_position + Vector3.DOWN * depth, collision_mask)
	ray.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	return depth if hit.is_empty() else maxf(0.0, global_position.y - Vector3(hit.position).y)

## Turns into light, or back into somebody with weight. The speed stays.
func transform_into(what: MagicForm) -> void:
	if what == form:
		return
	_let_go()
	stance.requested_crouch = false
	stance.apply(RunnerStance.Kind.STAND)
	floating = false
	sprinting = false
	hops = 0
	if mode == Mode.SWIM:
		_stand_up()
	form = what
	floor_snap_length = 0.0 if form != null else tuning.floor_snap

func set_flying(on: bool) -> void:
	reset_motion()
	flying = on
	mode = Mode.AIR if on else Mode.GROUND

func reset_motion() -> void:
	velocity = Vector3.ZERO
	hops = 0
	submerged = 0.0
	_leap_left = 0.0
	floor_snap_length = 0.0 if form != null else tuning.floor_snap
	_grace = 0.0
	_slide_buffer = 0.0
	ground_speed = 0.0
	sprinting = false
	slide_left = 0.0
	dash_cooldown_left = 0.0
	_dash_left = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_airborne_time = 0.0
	_slide_recovery = 0.0
	_landing_drag = 0.0
	_probe_left = 0.0
	_ledge.clear()
	_reset_air_actions()
	stance.requested_crouch = false
	stance.apply(RunnerStance.Kind.STAND)
	mode = Mode.GROUND
	stamina.refill()
	repositioned.emit()

## Throws the runner up again, off the back of something. Whatever could be
## done once in the air can be done again.
func bounce(speed: float) -> void:
	_let_go()
	velocity.y = speed
	jumped.emit()

## Knocks the runner away. The controls come back after a moment.
func shove(push: Vector3) -> void:
	_let_go()
	velocity = push
	_wall_jump_left = 0.24

func _let_go() -> void:
	_finish_slide()
	_finish_wall()
	_ledge.clear()
	_dash_left = 0.0
	_jump_buffer = 0.0
	_coyote = 0.0
	_reset_air_actions()
	stance.settle()
	mode = Mode.AIR

func traversal_fraction() -> float:
	if form != null:
		# How far the body lies down in the air.
		return clampf(velocity.length() / form.flight_speed, 0.0, 1.0)
	if mode == Mode.VAULT or mode == Mode.MANTLE:
		return _ledge.fraction
	if mode == Mode.SWIM:
		# 0 at the surface, 1 for a diver.
		return smoothstep(0.08, 0.62, submerged - tuning.float_depth)
	if mode == Mode.DASH:
		return 1.0 - clampf(_dash_left / maxf(tuning.dash_seconds, 0.02), 0.0, 1.0)
	return 0.0

## Which side a wall is on, or in flight how steeply it goes up.
func pose_side() -> float:
	return clampf(velocity.y / maxf(velocity.length(), 1.0), -1.0, 1.0) if form != null or mode == Mode.SWIM else wall_tilt

func dash_direction() -> Vector3:
	return _dash_direction

func _tick_timers(command: MoveCommand, delta: float) -> void:
	_jump_buffer = tuning.buffer_seconds if command.jump else maxf(0.0, _jump_buffer - delta)
	_slide_recovery = maxf(0.0, _slide_recovery - delta)
	_wall_jump_left = maxf(0.0, _wall_jump_left - delta)
	_probe_left = maxf(0.0, _probe_left - delta)
	_landing_drag = maxf(0.0, _landing_drag - delta)
	_grace = maxf(0.0, _grace - delta)
	_leap_left = maxf(0.0, _leap_left - delta)
	_slide_buffer = tuning.slide_buffer if command.slide else maxf(0.0, _slide_buffer - delta)
	dash_cooldown_left = maxf(0.0, dash_cooldown_left - delta)
	stamina.apply_training(_factor("endurance"), _skill("recovery"), _skill("efficiency"))

func _try_jump(command: MoveCommand, grounded: bool, planar: Vector3) -> bool:
	if _jump_buffer <= 0.0 or not stance.can_fit(RunnerStance.Kind.STAND):
		return false
	if _coyote > 0.0:
		_finish_slide()
		stance.requested_crouch = false
		stance.apply(RunnerStance.Kind.STAND)
		_hop(command, planar)
		last_takeoff_speed = Vector2(velocity.x, velocity.z).length()
		velocity.y = tuning.jump_speed * _factor("jump_power") * lerpf(1.0, 0.80, wading())
		_jump_buffer = 0.0
		_coyote = 0.0
		aerial_move = ""
		jumped.emit()
		return true

	if grounded or not command.jump:
		return false
	if _skill("wall_jump") and _wall_jump_left <= 0.0:
		var normal := _wall_normal if mode == Mode.WALL_RUN else _find_wall(command.direction, planar, false)
		var surface := _ledge.wall_rid
		if normal != Vector3.ZERO and surface.is_valid() and (tuning.wall_repeat_allowed or not _jumped_walls.has(surface)):
			_jumped_walls.append(surface)
			_finish_wall()
			_wall_locked = true
			_wall_jump_left = tuning.wall_jump_lock
			velocity = planar.slide(normal) * 0.88 + normal * tuning.wall_jump_out
			velocity.y = tuning.wall_jump_up * _factor("jump_power")
			_jump_buffer = 0.0
			aerial_move = "wall_jump"
			parkour_action.emit("wall_jump")
			traversal_started.emit("wall_jump")
			return true

	if _skill("double_jump") and not _double_used:
		_double_used = true
		_finish_wall()
		velocity.y = tuning.double_jump_speed * _factor("jump_power")
		_jump_buffer = 0.0
		aerial_move = "double_jump"
		parkour_action.emit("double_jump")
		traversal_started.emit("double_jump")
		return true
	return false

## A jump out of a landing keeps the pace and adds a little, as long as the
## runner goes on in the same direction.
func _hop(command: MoveCommand, planar: Vector3) -> void:
	var speed := planar.length()
	var onward := speed > tuning.run_speed * 0.8 and planar.dot(command.direction) > speed * 0.70
	if _grace <= 0.0 or not onward:
		hops = 0
		return
	hops += 1
	var limit := tuning.hop_limit * _factor("speed")
	if speed < limit:
		var boosted := planar / speed * minf(limit, speed + tuning.hop_gain)
		velocity.x = boosted.x
		velocity.z = boosted.z
	hopped.emit(hops)

func _try_ledge(command: MoveCommand, grounded: bool, planar: Vector3) -> bool:
	if slide_left > 0.0 or mode == Mode.WALL_RUN or stance.kind != RunnerStance.Kind.STAND:
		return false
	if command.walk or command.direction.length_squared() < 0.30:
		return false
	if not command.jump and (not grounded or _probe_left > 0.0 or planar.length() < tuning.vault_min_speed):
		return false
	_probe_left = tuning.ledge_probe_interval
	var direction := command.direction.normalized()
	if not command.jump and planar.normalized().dot(direction) < 0.80:
		return false
	if not _ledge.plan(direction, planar.length(), _factor("agility"), grounded, command.jump):
		return false
	mode = Mode.VAULT if _ledge.vaulting else Mode.MANTLE
	_jump_buffer = 0.0
	_coyote = 0.0
	sprinting = false
	travel_heading = direction
	traversal_started.emit("vault" if _ledge.vaulting else "mantle")
	return true

func _advance_climb(command: MoveCommand, delta: float) -> void:
	var from := global_position
	var clear := _ledge.advance(delta)
	var displacement := global_position - from
	ground_speed = Vector2(displacement.x, displacement.z).length() / delta
	stamina.tick(delta, false, command.sprint)
	if _ledge.climbing:
		return
	mode = Mode.AIR
	_airborne_time = 0.12
	velocity = _ledge.heading * _ledge.exit_speed if clear else Vector3.ZERO
	velocity.y = -0.8
	if clear:
		parkour_action.emit("vault" if _ledge.vaulting else "mantle")

func _find_wall(wanted: Vector3, planar: Vector3, running: bool) -> Vector3:
	var tangent := planar.normalized()
	if tangent.is_zero_approx():
		tangent = wanted.normalized() if not wanted.is_zero_approx() else travel_heading
	var side := tangent.cross(Vector3.UP).normalized()
	var normal := _ledge.wall(side, running)
	if normal == Vector3.ZERO:
		normal = _ledge.wall(-side, running)
	if normal == Vector3.ZERO and not running and wanted.length_squared() > 0.20:
		normal = _ledge.wall(wanted.normalized(), false)
	return normal

func _wall_run(command: MoveCommand, grounded: bool, planar: Vector3, delta: float) -> bool:
	var continuing := mode == Mode.WALL_RUN
	var eligible := (
		not grounded and command.sprint and stamina.can_sprint()
		and _skill("wall_run") and stance.kind == RunnerStance.Kind.STAND
		and (continuing or (not _wall_locked and planar.length() >= tuning.wall_run_min_speed))
		and _wall_elapsed < tuning.wall_run_seconds
	)
	if not eligible:
		_finish_wall()
		return false
	var wall := _ledge.wall(-_wall_normal, true) if continuing else _find_wall(command.direction, planar, true)
	if wall == Vector3.ZERO or command.direction.dot(wall) > 0.42:
		_finish_wall()
		return false

	var along := planar.slide(wall).normalized()
	if along.length_squared() < 0.5:
		_finish_wall()
		return false
	if not continuing:
		_wall_locked = true
		_wall_elapsed = 0.0
		velocity.y = maxf(tuning.wall_approach_lift, velocity.y * 0.45)
		traversal_started.emit("wall_run")
	_wall_normal = wall
	mode = Mode.WALL_RUN
	wall_tilt = signf(along.cross(Vector3.UP).dot(wall))
	sprinting = false
	_wall_elapsed += delta
	var speed := maxf(tuning.wall_run_speed * _factor("speed"), minf(planar.length(), tuning.sprint_speed))
	var horizontal := along * speed - wall * 1.10
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity.y -= tuning.wall_gravity * delta
	_move_with_contacts(false, delta)
	stamina.tick(delta, false, command.sprint, true)
	if is_on_floor() or ground_speed < tuning.wall_run_min_speed * 0.65:
		_finish_wall()
		_update_mode(is_on_floor())
	return true

func _finish_wall() -> void:
	if mode == Mode.WALL_RUN:
		if _wall_elapsed >= tuning.wall_min_credit_seconds:
			parkour_action.emit("wall_run")
		mode = Mode.AIR
	_wall_normal = Vector3.ZERO
	wall_tilt = 0.0

func _begin_dash(command: MoveCommand, grounded: bool, planar: Vector3) -> bool:
	if not command.dash or dash_cooldown_left > 0.0 or not stance.can_fit(RunnerStance.Kind.STAND):
		return false
	if (grounded and not _skill("ground_dash")) or (not grounded and (_air_dash_used or not _skill("air_dash"))):
		return false
	if slide_left > 0.0 and stance.requested_crouch:
		return false
	_finish_slide()
	_finish_wall()
	stance.requested_crouch = false
	stance.apply(RunnerStance.Kind.STAND)
	_dash_direction = command.direction.normalized()
	if _dash_direction.is_zero_approx():
		_dash_direction = planar.normalized() if planar.length_squared() > 0.2 else travel_heading
	_dash_air = not grounded
	_air_dash_used = _air_dash_used or _dash_air
	dash_cooldown_left = tuning.dash_cooldown / (fleet * fleet)
	_dash_left = tuning.dash_seconds
	_jump_buffer = 0.0
	mode = Mode.DASH
	sprinting = false
	parkour_action.emit("dash")
	traversal_started.emit("dash")
	return true

func _advance_dash(command: MoveCommand, delta: float) -> void:
	var y := 0.04 if _dash_air else -0.65
	velocity = _dash_direction * tuning.dash_speed * _factor("speed")
	velocity.y = y
	_move_with_contacts(is_on_floor(), delta)
	_dash_left -= delta
	stamina.tick(delta, false, command.sprint)
	if _dash_left <= 0.0 or ground_speed < tuning.dash_speed * 0.48:
		_dash_left = 0.0
		var carry := minf(ground_speed, tuning.dash_exit_speed)
		velocity = _dash_direction * carry
		velocity.y = -0.6 if is_on_floor() else -0.25
		_update_mode(is_on_floor())

func _begin_slide(command: MoveCommand, planar: Vector3, grounded: bool) -> void:
	if _slide_buffer <= 0.0 or not grounded or _slide_recovery > 0.0 or slide_left > 0.0:
		return
	if planar.length() < tuning.slide_entry_speed:
		return
	slide_left = tuning.slide_seconds
	_slide_buffer = 0.0
	# A slide out of a jump keeps its speed. Only a run gets the extra push.
	_slide_boost = planar.length() < tuning.slide_limit - tuning.slide_impulse
	stance.apply(RunnerStance.Kind.SLIDE)
	slide_started.emit()

func _finish_slide() -> void:
	if slide_left <= 0.0 and (mode != Mode.SLIDE or _slide_recovery > 0.0):
		return
	slide_left = 0.0
	_slide_recovery = tuning.slide_cooldown
	stance.settle()
	slide_ended.emit()

func _slide_velocity(planar: Vector3, target: Vector3, grounded: bool, delta: float) -> Vector3:
	var direction := planar.normalized()
	var speed := planar.length()
	if _slide_boost:
		speed += tuning.slide_impulse
		_slide_boost = false
	if target.length_squared() > 0.25 and direction.dot(target.normalized()) > 0.0:
		direction = direction.slerp(target.normalized(), minf(1.0, tuning.slide_steer * _factor("agility") * delta))
	var grade := Vector3.DOWN.slide(get_floor_normal()).dot(direction) if grounded else 0.0
	# Gravity offsets braking on descents. The speed cap and recovery prevent
	# repeated slide entries from providing a cumulative speed increase.
	speed += (grade * tuning.slide_downhill_acceleration - tuning.slide_braking - 16.0 * wading()) * delta
	return direction * clampf(speed, 0.0, tuning.slide_limit)

func _apply_gravity(grounded: bool, delta: float) -> void:
	if grounded and velocity.y <= 0.0:
		velocity.y = -0.75
	else:
		var gravity := tuning.rising_gravity if velocity.y > 0.0 else tuning.falling_gravity
		velocity.y = maxf(-tuning.terminal_speed, velocity.y - gravity * delta)

func _levitate(command: MoveCommand, grounded: bool, delta: float) -> void:
	if grounded or not command.holding_jump or velocity.y > 0.0 or _float_left <= 0.0 or not _skill("levitation"):
		return
	floating = true
	_float_left -= delta
	velocity.y = maxf(velocity.y, move_toward(velocity.y, -tuning.levitation_fall, 70.0 * delta))

func _drive_velocity(planar: Vector3, command: MoveCommand, grounded: bool, delta: float) -> Vector3:
	var pace := tuning.walk_speed if command.walk else tuning.run_speed
	if stance.kind != RunnerStance.Kind.STAND:
		pace = tuning.crouch_speed
	elif sprinting:
		pace = tuning.sprint_speed
	pace *= _factor("speed") * burden
	var water := wading()
	if grounded:
		pace *= lerpf(1.0, tuning.wade_keep, water)
	var input := command.direction.limit_length()
	var alignment := planar.normalized().dot(input.normalized())
	if not grounded:
		return _steer(planar, input, pace, alignment, delta)

	var target := input * pace
	var acceleration := tuning.acceleration
	if target.is_zero_approx():
		acceleration = tuning.braking
	elif alignment < 0.55:
		acceleration = tuning.turn_acceleration
	elif planar.length() > pace + 0.15:
		if _grace > 0.0 and water <= 0.0:
			return planar
		acceleration = tuning.momentum_decay + 22.0 * water
	if _landing_drag > 0.0:
		acceleration *= 0.72
	return planar.move_toward(target, acceleration * _factor("agility") * delta)

## In the air the runner turns without losing speed, and only slows down by
## pulling back.
func _steer(planar: Vector3, input: Vector3, pace: float, alignment: float, delta: float) -> Vector3:
	var speed := planar.length()
	var limit := maxf(pace, tuning.hop_limit * _factor("speed"))
	if speed > limit:
		speed = move_toward(speed, limit, tuning.overspeed_drag * delta)
		planar = planar.normalized() * speed
	if input.is_zero_approx():
		return planar
	var agility := _factor("agility")
	if alignment < -0.25:
		return planar.move_toward(input * pace, tuning.air_reversal * agility * delta)
	var steered := planar.move_toward(input * maxf(pace, speed), tuning.air_acceleration * agility * delta)
	if speed <= pace or alignment <= 0.0:
		return steered
	var turn := deg_to_rad(tuning.air_turn) * agility * delta
	var gap := planar.signed_angle_to(input, Vector3.UP)
	return planar.rotated(Vector3.UP, clampf(gap, -turn, turn))

func _move_with_contacts(was_grounded: bool, delta: float) -> void:
	# Water breaks a fall.
	var impact_speed := maxf(0.0, -velocity.y) * (1.0 - 0.75 * wading())
	move_and_slide()
	var real := own_velocity()
	var horizontal := Vector3(real.x, 0.0, real.z)
	ground_speed = horizontal.length()
	if ground_speed > 0.35:
		travel_heading = horizontal.normalized()
	if not is_on_floor():
		_airborne_time += delta
		return
	if not was_grounded and _airborne_time > 0.05:
		if mode == Mode.WALL_RUN:
			_finish_wall()
		touched_down.emit(impact_speed)
		if impact_speed > tuning.landing_feedback_threshold:
			landed.emit(impact_speed)
		if impact_speed >= tuning.hard_landing_threshold and mode != Mode.DASH:
			velocity.x *= tuning.hard_landing_keep
			velocity.z *= tuning.hard_landing_keep
			_landing_drag = 0.15
		_grace = tuning.landing_grace
		_reset_air_actions()
	_airborne_time = 0.0

## How fast the runner goes over the ground below them. A stone that carries
## somebody does not make them run.
func own_velocity() -> Vector3:
	return get_real_velocity() - (get_platform_velocity() if is_on_floor() else Vector3.ZERO)

func _reset_air_actions() -> void:
	_wall_locked = false
	_wall_normal = Vector3.ZERO
	_wall_elapsed = 0.0
	_wall_jump_left = 0.0
	wall_tilt = 0.0
	_jumped_walls.clear()
	_double_used = false
	_air_dash_used = false
	_float_left = tuning.levitation_seconds
	aerial_move = ""

func _update_mode(grounded: bool) -> void:
	if slide_left > 0.0:
		mode = Mode.SLIDE
	elif not grounded:
		mode = Mode.AIR
	elif stance.kind == RunnerStance.Kind.CROUCH:
		mode = Mode.CROUCH
	elif stance.kind == RunnerStance.Kind.SLIDE:
		mode = Mode.LOW_CLEARANCE
	else:
		mode = Mode.GROUND

func _skill(id: String) -> bool:
	return lent.has(id) or is_instance_valid(progression) and progression.has_skill(id)

func _factor(id: String) -> float:
	return (progression.factor(id) if is_instance_valid(progression) else 1.0) * (fleet if id == "speed" else 1.0)
