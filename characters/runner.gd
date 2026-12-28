class_name SunskipRunner
extends RunnerMotor

@onready var local_input: LocalRunnerInput = $LocalInput
@onready var visual: RunnerAnimator = $Visual
@onready var interactions: InteractionProbe = $InteractionProbe

## Emitted after a fall into the clouds, once the runner stands on land again.
signal recovered

const EDGE_CLEARANCE := 1.3

var automatic_simulation := true
var mark: AstralMark
var spawn := Vector3.ZERO
var _safe_spot := Vector3.ZERO
var _safe_wait := 0.0
var _last_speed := 0.0
var _acceleration := 0.0
var _turn := 0.0

func _ready() -> void:
	super()
	mark = AstralMark.wear(visual)
	traversal_started.connect(func(id: String) -> void:
		if id in ["dash", "double_jump", "wall_jump"]:
			mark.flare())
	jumped.connect(visual.clear_reaction)
	landed.connect(func(impact: float) -> void:
		visual.mark_landing(impact, impact >= tuning.hard_landing_threshold))

func _physics_process(delta: float) -> void:
	if automatic_simulation:
		simulate(local_input.sample(), delta)
		_watch_footing(delta)
	_face_travel(delta)

func _process(delta: float) -> void:
	visual.animate(animation_clip(), ground_speed, _acceleration, _turn, delta, traversal_fraction(), wall_tilt)
	mark.drawing = mode == Mode.WALL_RUN or floating

func _watch_footing(delta: float) -> void:
	if global_position.y < ValleyGround.FALL_LIMIT:
		place_at(_safe_spot, local_input.camera_yaw)
		recovered.emit()
		return
	_safe_wait -= delta
	if _safe_wait > 0.0 or mode != Mode.GROUND or not is_on_floor():
		return
	_safe_wait = 0.25
	var at := Vector2(global_position.x, global_position.z)
	if ValleyGround.edge_margin(at) > EDGE_CLEARANCE and ValleyGround.river_edge(at.x, at.y) > 0.0:
		_safe_spot = global_position + Vector3.UP * 0.05

func _face_travel(delta: float) -> void:
	var real := get_real_velocity()
	var direction := Vector3(real.x, 0.0, real.z)
	if mode in [Mode.VAULT, Mode.MANTLE, Mode.DASH]:
		direction = travel_heading
	_turn = 0.0
	if direction.length_squared() > 0.28:
		var heading := atan2(-direction.x, -direction.z)
		_turn = angle_difference(visual.rotation.y, heading)
		visual.rotation.y = lerp_angle(visual.rotation.y, heading, 1.0 - exp(-tuning.turn_response * delta))
	_acceleration = (ground_speed - _last_speed) / maxf(delta, 0.001)
	_last_speed = ground_speed

func respawn() -> void:
	place_at(spawn, local_input.camera_yaw)

func place_at(at: Vector3, heading: float) -> void:
	global_position = at
	_safe_spot = at
	reset_motion()
	travel_heading = Vector3.FORWARD.rotated(Vector3.UP, heading)
	visual.rotation.y = heading
	visual.clear_reaction()
	reset_physics_interpolation()

func animation_clip() -> RunnerAnimator.Clip:
	match mode:
		Mode.AIR:
			if floating:
				return RunnerAnimator.Clip.JUMP
			if velocity.y > 0.55 and aerial_move == "wall_jump":
				return RunnerAnimator.Clip.WALL_JUMP
			if velocity.y > 0.55 and aerial_move == "double_jump":
				return RunnerAnimator.Clip.DOUBLE_JUMP
			return RunnerAnimator.Clip.JUMP if velocity.y > 0.55 else RunnerAnimator.Clip.FALL
		Mode.VAULT:
			return RunnerAnimator.Clip.VAULT
		Mode.MANTLE:
			return RunnerAnimator.Clip.MANTLE
		Mode.WALL_RUN:
			return RunnerAnimator.Clip.WALL_RUN
		Mode.DASH:
			return RunnerAnimator.Clip.DASH
		Mode.SLIDE, Mode.LOW_CLEARANCE:
			return RunnerAnimator.Clip.SLIDE
		Mode.CROUCH:
			return RunnerAnimator.Clip.CROUCH_WALK if ground_speed > 0.24 else RunnerAnimator.Clip.CROUCH
	if ground_speed < 0.20:
		return RunnerAnimator.Clip.IDLE
	if sprinting and ground_speed > tuning.run_speed + 0.65:
		return RunnerAnimator.Clip.SPRINT
	if ground_speed < tuning.walk_speed + 0.30:
		return RunnerAnimator.Clip.WALK
	return RunnerAnimator.Clip.RUN
