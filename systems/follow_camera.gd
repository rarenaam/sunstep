class_name FollowCamera
extends Node3D

@export_group("Orbit")
@export_range(0.1, 3.0) var sensitivity := 1.0
@export var angular_scale := 0.0025
@export var orbit_response := 38.0
@export var min_pitch := -62.0
@export var max_pitch := 29.0
@export var start_yaw := -7.0
@export var start_pitch := -12.0
@export var distance := 4.65
@export var shoulder := 0.63

@export_group("Follow")
@export var standing_height := 1.41
@export var crouch_height := 0.96
@export var slide_height := 0.70
@export var follow_response := 17.0
@export var height_response := 10.0
@export var collision_radius := 0.24
@export_flags_3d_physics var collision_mask := 17
@export var release_response := 6.3

@export_group("Motion")
@export var neutral_fov := 58.0
@export var sprint_fov := 64.0
@export var step_bob := 0.021
@export var sprint_shake := 0.012
@export var landing_dip := 0.075
@export var wall_bank_degrees := 5.2
@export var dash_fov_boost := 7.0
@export var soar_fov := 72.0
## How much further away the camera hangs in the Astral Form.
@export var soar_distance := 0.85
@export var rift_fov_boost := 26.0
@export var dive_degrees := 34.0

@export_group("Free camera")
@export var loose_speed := 8.0
@export var loose_boost := 5.0
@export var loose_response := 7.0

@onready var view: Camera3D = $View

var target: SunskipRunner
var yaw := 0.0
var pitch := 0.0
var motion_effects := true
var arm_length := 0.0
var unobstructed_length := 0.0
var anchor_height := 0.0
## How strongly a rift draws the picture in, from 0 to 1.
var pull := 0.0
## Looks down along a fall, from 0 to 1.
var dive := 0.0
## A picture that somebody else composes: from 0, the runner's own camera, to 1.
var shot_share := 0.0
## Flies around by itself and leaves the runner where they are, also while the
## world stands still. For the Developer Tools.
var loose := false
## A page is open, so the loose camera stays where it is.
var waiting := false
## The runner is not in the picture.
var alone := false
var _loose_at := Vector3.ZERO
var _loose_turn := Vector2.ZERO
var _loose_wanted := Vector2.ZERO
var _loose_motion := Vector3.ZERO
var _loose_fov := 58.0
var _shot := Transform3D.IDENTITY
var _shot_fov := 50.0
var _dive := 0.0
var _soar := 0.0
var _wanted_yaw := 0.0
var _wanted_pitch := 0.0
var _follow := Vector3.ZERO
var _phase := 0.0
var _dip := 0.0
var _bank := 0.0
var _dash_motion := 0.0
var _dash_side := 0.0
## How far the camera is lifted to stay on the same side of the water.
var _keel := 0.0
var _query := PhysicsShapeQueryParameters3D.new()

func attach(runner: SunskipRunner) -> void:
	target = runner
	yaw = deg_to_rad(start_yaw)
	pitch = deg_to_rad(start_pitch)
	_wanted_yaw = yaw
	_wanted_pitch = pitch
	_follow = target.global_position
	anchor_height = standing_height
	target.local_input.camera_yaw = yaw
	target.visual.rotation.y = yaw
	var camera_sphere := SphereShape3D.new()
	camera_sphere.radius = collision_radius
	_query.shape = camera_sphere
	_query.exclude = [target.get_rid()]
	_query.collision_mask = collision_mask
	target.landed.connect(_on_land)
	target.traversal_started.connect(_on_traversal)
	view.fov = neutral_fov
	_step(1.0, true)

func face(direction: Vector3) -> void:
	_wanted_yaw = atan2(-direction.x, -direction.z)
	yaw = _wanted_yaw
	target.local_input.camera_yaw = yaw
	_follow = target.global_position
	_bank = 0.0
	_dash_motion = 0.0
	_dip = 0.0

## Goes on from here at once, without gliding over from where it was.
func settle(at: Vector3) -> void:
	_follow = at
	pull = 0.0
	_dive = 0.0

## Where the composed picture is taken from and what is in its middle.
func compose(at: Vector3, look: Vector3, fov := 50.0) -> void:
	_shot = Transform3D(Basis.looking_at(look - at, Vector3.UP), at)
	_shot_fov = fov

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and target != null:
		orbit(event.screen_relative)

func orbit(mouse_delta: Vector2) -> void:
	var scale_factor := sensitivity * angular_scale
	if loose:
		_loose_wanted.x -= mouse_delta.x * scale_factor
		_loose_wanted.y = clampf(_loose_wanted.y - mouse_delta.y * scale_factor, -1.5, 1.5)
		return
	_wanted_yaw = wrapf(_wanted_yaw - mouse_delta.x * scale_factor, -PI, PI)
	_wanted_pitch = clampf(_wanted_pitch - mouse_delta.y * scale_factor, deg_to_rad(min_pitch), deg_to_rad(max_pitch))

func _process(delta: float) -> void:
	# Follow the interpolated runner every drawn frame. Mouse look then runs at
	# the screen's refresh rate instead of the 60 Hz physics rate.
	if not is_instance_valid(target):
		return
	if not get_tree().paused:
		_step(delta, false)
	if loose:
		_drift(delta / maxf(Engine.time_scale, 0.01))
	if alone:
		target.visual.visible = false

# --- The free camera ---

## Lets go of the runner, from exactly what is on the screen now.
func let_loose(on: bool) -> void:
	if on == loose:
		return
	loose = on
	process_mode = Node.PROCESS_MODE_ALWAYS if on else Node.PROCESS_MODE_PAUSABLE
	_loose_motion = Vector3.ZERO
	if on:
		var seen := view.global_basis.get_euler()
		_loose_at = view.global_position
		_loose_turn = Vector2(seen.y, seen.x)
		_loose_wanted = _loose_turn
		_loose_fov = view.fov
	elif target != null:
		_step(0.0, false)

func _drift(delta: float) -> void:
	_loose_turn = _loose_turn.lerp(_loose_wanted, 1.0 - exp(-orbit_response * delta))
	var turn := Basis.from_euler(Vector3(_loose_turn.y, _loose_turn.x, 0.0))
	var way := Vector3.ZERO
	if not waiting:
		var flat := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
		way = turn * Vector3(flat.x, 0.0, flat.y) + Vector3.UP * (Input.get_action_strength("jump") - Input.get_action_strength("slide"))
	var speed := loose_speed * (loose_boost if Input.is_action_pressed("sprint") else 1.0)
	_loose_motion = _loose_motion.lerp(way.limit_length() * speed, 1.0 - exp(-loose_response * delta))
	_loose_at += _loose_motion * delta
	view.global_transform = Transform3D(turn, _loose_at)
	view.fov = _loose_fov
	target.visual.visible = _loose_at.distance_to(target.global_position + Vector3.UP) > 0.6

func _step(delta: float, snap: bool) -> void:
	# The mouse is as quick in slow motion as it always is.
	var orbital_blend := 1.0 - exp(-orbit_response * delta / maxf(Engine.time_scale, 0.01))
	yaw = lerp_angle(yaw, _wanted_yaw, orbital_blend)
	pitch = lerpf(pitch, _wanted_pitch, orbital_blend)
	target.local_input.camera_yaw = yaw
	target.local_input.camera_pitch = pitch
	var wanted_height := standing_height
	match target.stance.kind:
		RunnerStance.Kind.CROUCH:
			wanted_height = crouch_height
		RunnerStance.Kind.SLIDE:
			wanted_height = slide_height
	if target.mode == RunnerMotor.Mode.SWIM:
		wanted_height = lerpf(target.submerged + 0.42, 0.80, target.traversal_fraction())
	elif target.submerged > 0.6:
		wanted_height = maxf(wanted_height, target.submerged + 0.42)
	anchor_height = lerpf(anchor_height, wanted_height, 1.0 - exp(-height_response * delta))
	var focus := target.global_position if snap else target.get_global_transform_interpolated().origin
	if snap or _follow.distance_squared_to(focus) > 20.25:
		_follow = focus
	else:
		var follow_weight := 1.0 - exp(-follow_response * delta)
		_follow = _follow.lerp(focus, follow_weight)

	_phase += delta * (5.0 + target.ground_speed * 1.5)
	_dip = move_toward(_dip, 0.0, delta * 0.31)
	_dash_motion = move_toward(_dash_motion, 0.0, delta * 2.45)
	var wanted_bank := deg_to_rad(wall_bank_degrees) * target.wall_tilt if motion_effects else 0.0
	_bank = lerpf(_bank, wanted_bank, 1.0 - exp(-8.6 * delta))
	var bob := 0.0
	var shake := 0.0
	if motion_effects and target.is_on_floor():
		bob = sin(_phase) * step_bob * clampf(target.ground_speed / 5.0, 0.0, 1.0)
		if target.sprinting:
			shake = sin(_phase * 2.71) * sprint_shake
	var pivot := _follow + Vector3.UP * (anchor_height + bob - (_dip if motion_effects else 0.0))
	_dive = lerpf(_dive, dive if motion_effects else 0.0, 1.0 - exp(-11.0 * delta))
	var orientation := Basis.from_euler(Vector3(maxf(pitch - deg_to_rad(dive_degrees) * _dive, deg_to_rad(-80.0)), yaw, _bank))
	_soar = lerpf(_soar, 1.0 if target.form != null else 0.0, 1.0 - exp(-4.0 * delta))
	var dash_offset := _dash_motion if motion_effects else 0.0
	var arm := orientation * Vector3(shoulder + shake - _dash_side * dash_offset * 0.18, 0.0,
		distance + dash_offset * 0.36 + soar_distance * _soar)
	_keel = lerpf(_keel, _past_the_surface(pivot, arm), 1.0 if snap else 1.0 - exp(-13.0 * delta))
	arm.y += _keel
	unobstructed_length = arm.length()
	_query.transform = Transform3D(Basis.IDENTITY, pivot)
	_query.motion = arm
	var allowed := unobstructed_length
	if not snap:
		var hit := get_world_3d().direct_space_state.cast_motion(_query)
		if hit.size() == 2 and hit[0] < 1.0:
			allowed = maxf(0.10, unobstructed_length * hit[0] - 0.055)

	if snap or allowed < arm_length:
		arm_length = allowed
	else:
		arm_length = lerpf(arm_length, allowed, 1.0 - exp(-release_response * delta))
	var eye := pivot + arm.normalized() * arm_length
	# A shorter arm may end on the wrong side after all.
	eye.y += _past_the_surface(pivot, eye - pivot)
	view.global_transform = Transform3D(orientation, eye)
	target.visual.visible = arm_length > 0.78
	var fast := motion_effects and (target.sprinting or target.mode == RunnerMotor.Mode.WALL_RUN)
	var wanted_fov := (sprint_fov if fast else neutral_fov) + dash_fov_boost * dash_offset
	if motion_effects and target.form != null:
		wanted_fov = lerpf(neutral_fov, soar_fov, target.traversal_fraction()) + dash_fov_boost * dash_offset
	if motion_effects and pull > 0.0:
		wanted_fov += rift_fov_boost * pull
	view.fov = lerpf(view.fov, wanted_fov, 1.0 - exp(-5.4 * delta))
	if shot_share > 0.0:
		var share := smoothstep(0.0, 1.0, shot_share)
		view.global_transform = view.global_transform.interpolate_with(_shot, share)
		view.fov = lerpf(neutral_fov, _shot_fov, share)
		target.visual.visible = view.global_position.distance_to(target.global_position + Vector3.UP) > 0.9

## Whoever has their head above the water sees it from above, and a diver from
## below. Returns how much higher the camera has to hang for that.
func _past_the_surface(pivot: Vector3, arm: Vector3) -> float:
	var eye := pivot + arm
	var top := WaterMap.level(Vector2(eye.x, eye.z))
	if top <= WaterMap.NONE:
		return 0.0
	var sunk := smoothstep(0.10, 0.60, top - pivot.y) if target.submerged > 0.0 or target.mode == RunnerMotor.Mode.SWIM else 0.0
	return maxf(0.0, top + 0.2 - eye.y) if sunk < 0.5 else minf(0.0, top - 0.2 - eye.y)

func _on_land(impact: float) -> void:
	_dip = clampf(impact / 9.0, 0.25, 1.0) * landing_dip

func _on_traversal(id: String) -> void:
	if id == "dash" and motion_effects:
		_dash_motion = 1.0
		_dash_side = target.dash_direction().dot(Vector3.RIGHT.rotated(Vector3.UP, yaw))
