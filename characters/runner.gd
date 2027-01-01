class_name SunskipRunner
extends RunnerMotor

@onready var local_input: LocalRunnerInput = $LocalInput
@onready var visual: RunnerAnimator = $Visual
@onready var interactions: InteractionProbe = $InteractionProbe

## Fell past the edge of an island. Whoever listens can carry the runner back;
## otherwise they are put on the last safe place at once.
signal fell
## Emitted after a fall into the clouds, once the runner is back above land.
signal recovered

const EDGE_CLEARANCE := 1.3
## How far below the edge of an island a fall is lost.
const LOST_BELOW := 7.5
## Two falls from the same place within this many seconds lead somewhere else.
const FALL_MEMORY := 9.0

var automatic_simulation := true
## Something else decides how the body moves, such as the Developer Tools that
## show one move over and over: gets the seconds since the last picture.
var posing := Callable()
var mark: AstralMark
var astral: AstralBody
var wake: WaterWake
var spawn := Vector3.ZERO
var _safe_spot := Vector3.ZERO
var _safe_wait := 0.0
var _since_fall := INF
var _last_rescue := Vector3.INF
var _last_speed := 0.0
var _acceleration := 0.0
var _turn := 0.0
var _aim_yaw := 0.0
var _aim_left := 0.0

func _ready() -> void:
	super()
	mark = AstralMark.wear(visual)
	astral = AstralBody.wear(visual)
	wake = WaterWake.wear(self)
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
	if not carried:
		wake.feel(global_position, velocity, mode == Mode.SWIM, visual.strokes, delta)

func _process(delta: float) -> void:
	if posing.is_valid():
		posing.call(delta)
		return
	visual.animate(animation_clip(), ground_speed, _acceleration, _turn, delta, traversal_fraction(), pose_side())
	mark.drawing = mode == Mode.WALL_RUN or floating or carried or form != null

func _watch_footing(delta: float) -> void:
	if carried or flying or form != null:
		return
	_since_fall += delta
	if _is_lost():
		fell.emit()
		if not carried:
			var spot := rescue_spot()
			place_at(spot, local_input.camera_yaw)
			recovered.emit()
		return
	_safe_wait -= delta
	if _safe_wait > 0.0 or mode != Mode.GROUND or not is_on_floor():
		return
	_safe_wait = 0.25
	var at := Vector2(global_position.x, global_position.z)
	if ValleyGround.edge_margin(at) > EDGE_CLEARANCE and ValleyGround.river_edge(at.x, at.y) > 0.0:
		_safe_spot = global_position + Vector3.UP * 0.05

## Below the edge of the nearest island with nothing left to land on.
func _is_lost() -> bool:
	if is_on_floor() or velocity.y > 0.0:
		return false
	if global_position.y < ValleyGround.FALL_LIMIT:
		return true
	if global_position.x < Drift.WEST and Drift.plan != null:
		return global_position.y < Drift.plan.depth_at(global_position) - LOST_BELOW
	var at := Vector2(global_position.x, global_position.z)
	var isle := ValleyGround.isle_at(at)
	var margin := isle.margin(at)
	var land := isle.lift if margin <= 0.0 else ValleyGround.height_on(isle, at.x, at.y)
	return global_position.y < land - LOST_BELOW

## The last safe place, or the arrival point of the island when that place has
## just failed or is gone.
func rescue_spot() -> Vector3:
	var spot := _safe_spot
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.6, spot + Vector3.DOWN * 1.2, collision_mask)
	ray.exclude = [get_rid()]
	# In the Drift somebody else counts the falls (see MissionRun).
	var again := spot.x > Drift.WEST and _since_fall < FALL_MEMORY and spot.distance_to(_last_rescue) < 2.0
	if again or get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		var isle := ValleyGround.isle_at(Vector2(spot.x, spot.z)).id
		spot = IslandAtlas.nearest(isle if IslandAtlas.has(isle) else IslandAtlas.HOME, spot).arrival_point()
	_since_fall = 0.0
	_last_rescue = spot
	return spot

## The last place with solid ground below it.
func footing() -> Vector3:
	return _safe_spot

## Falls lead back to here from now on.
func secure(spot: Vector3) -> void:
	_safe_spot = spot

## Looks where the hand throws: with the whole body when standing, with the
## upper body on the run.
func aim_at(yaw: float, seconds := 0.45) -> void:
	_aim_yaw = yaw
	_aim_left = seconds

func _face_travel(delta: float) -> void:
	_aim_left = maxf(0.0, _aim_left - delta)
	if carried:
		_turn = 0.0
		return
	var real := own_velocity()
	var direction := Vector3(real.x, 0.0, real.z)
	if mode in [Mode.VAULT, Mode.MANTLE, Mode.DASH]:
		direction = travel_heading
	_turn = 0.0
	if _aim_left > 0.0:
		visual.twist = clampf(angle_difference(visual.rotation.y, _aim_yaw), -1.25, 1.25)
		if direction.length_squared() <= 0.28 or mode == Mode.AIR:
			visual.rotation.y = lerp_angle(visual.rotation.y, _aim_yaw, 1.0 - exp(-18.0 * delta))
			direction = Vector3.ZERO
	if direction.length_squared() > 0.28:
		var heading := atan2(-direction.x, -direction.z)
		_turn = angle_difference(visual.rotation.y, heading)
		visual.rotation.y = lerp_angle(visual.rotation.y, heading, 1.0 - exp(-tuning.turn_response * (0.4 if mode == Mode.SWIM else 1.0) * delta))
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
	if form != null:
		return RunnerAnimator.Clip.SOAR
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
		Mode.SWIM:
			return RunnerAnimator.Clip.SWIM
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
