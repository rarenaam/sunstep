class_name RiftPassage
extends Node3D
## Carries the runner through a rift: into one opening, across, and out of the
## next. Falls and journeys both come through here, so there is only ever one
## crossing at a time and nothing else moves the runner meanwhile.

signal started
signal finished
## A fall ended well.
signal caught

const OPEN_SOUND := preload("res://assets/audio/rift_open.wav")
const CROSS_SOUND := preload("res://assets/audio/rift_cross.wav")
const ARRIVE_SOUND := preload("res://assets/audio/rift_arrive.wav")
const LIGHT := Color("#dff6ff")
## The rift to The Beyond.
const VIOLET_LIGHT := Color("#c08bff")
const NULL_LIGHT := Color("#2b1f40")
## What a whole body needs above and below an opening, in meters.
const BODY := 1.85

@export_group("Timing")
@export var fall_seconds := 0.66
@export var walk_seconds := 0.60
@export var leave_seconds := 0.50
@export_group("Openings")
@export var fall_size := Vector2(2.1, 2.1)
@export var walk_size := Vector2(1.45, 2.05)
## How far below a falling runner the rift opens.
@export var fall_lead := 5.2
@export var drop_height := 2.55

var busy := false
## The runner has passed the first opening.
var went_through := false

var _runner: SunskipRunner
var _camera: FollowCamera
var _veil: RiftVeil
var _in := RiftGate.new()
var _out := RiftGate.new()
var _sound := AudioStreamPlayer.new()
var _bodies: Array[MeshInstance3D] = []
var _path: Array[Vector3] = []
var _clock := 0.0
var _seconds := 0.0
var _leaving := false
var _own_move := false
var _plan := {}
var _colors := ""

func setup(runner: SunskipRunner, camera: FollowCamera, veil: RiftVeil) -> void:
	_runner = runner
	_camera = camera
	_veil = veil
	for gate: RiftGate in [_in, _out]:
		add_child(gate)
	_sound.bus = &"Effects"
	_sound.max_polyphony = 3
	_sound.volume_db = -7.0
	add_child(_sound)
	for node in runner.visual.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).skin != null and node != runner.mark:
			_bodies.push_back(node)
	runner.repositioned.connect(func() -> void:
		if busy and not _own_move:
			stop())

## A rift opens below the falling runner and drops them on solid ground.
func catch_fall(spot: Vector3, heading: float) -> bool:
	if busy:
		return false
	var at := _runner.global_position
	var drift := Vector3(_runner.velocity.x, 0.0, _runner.velocity.z) * fall_seconds * 0.5
	for gate: RiftGate in [_in, _out]:
		gate.paint(Color("#e6fcff"), Color("#299eff"), Color("#0d1a5c"))
	var opening := _clear_of_rock(at + drift + Vector3.DOWN * fall_lead)
	_in.unfold(opening, Vector3.DOWN, fall_size, fall_seconds * 0.6)
	_start(fall_seconds, [at, at.lerp(opening, 0.5) + drift * 0.3, opening + Vector3.DOWN * BODY])
	_plan = {"dive": true, "cut": Vector4(0, -1, 0, -opening.y), "to": spot, "heading": heading, "turn": false, "tint": LIGHT, "halfway": Callable()}
	_plan.merge(_drop_onto(spot))
	_runner.mode = RunnerMotor.Mode.AIR
	return true

## Through an upright rift, or through one that opens below whoever is too far
## away from it, and out of the rift on the other side. Slowness makes it longer.
func travel(rift: Vector3, spot: IslandAtlas.Spot, tint: Color, halfway: Callable, slowness := 1.0) -> bool:
	if busy:
		return false
	var violet := tint == VIOLET_LIGHT
	for gate: RiftGate in [_in, _out]:
		gate.paint(Color("#f7e0ff") if violet else Color("#e6fcff"), Color("#a842ff") if violet else Color("#299eff"), Color("#170538") if violet else Color("#0d1a5c"))
	var at := _runner.global_position
	var toward := (rift - at) * Vector3(1, 0, 1)
	if toward.length() < 7.0 and absf(rift.y - at.y) < 1.6:
		var way := toward.normalized() if toward.length() > 0.5 else -_runner.visual.global_basis.z
		var middle := rift + Vector3.UP * walk_size.y * 0.92
		_in.unfold(middle, way, walk_size, walk_seconds * slowness * 0.55)
		# Around Tharser, not through him.
		_start(walk_seconds * slowness, [at, at.lerp(rift, 0.55), rift + way * 0.95])
		_plan = {"dive": false, "cut": Vector4(way.x, 0.0, way.z, way.dot(rift))}
		_runner.mode = RunnerMotor.Mode.GROUND
	else:
		var opening := at + Vector3.UP * 0.05
		_in.unfold(opening, Vector3.DOWN, fall_size, fall_seconds * 0.4)
		_start(fall_seconds, [at, at + Vector3.UP * 0.55, opening + Vector3.DOWN * BODY])
		_plan = {"dive": true, "cut": Vector4(0, -1, 0, -opening.y)}
		_runner.mode = RunnerMotor.Mode.AIR
	# The far side opens right where travelers arrive, clear of Tharser's own
	# rift, so it is not in the way of the first look around.
	_colors = "violet" if violet else "mark"
	if tint != NULL_LIGHT:
		ArcaneShow.play("rift_departure", at, 0.95, _runner.visual.global_basis.x, _colors)
	var out := spot.arrival_point()
	var ahead := spot.facing()
	var there := out - ahead * 2.1
	there.y = ValleyGround.height(there.x, there.z) + 0.10
	_plan.slowness = slowness
	_plan.merge({"to": out, "heading": spot.heading, "turn": true, "tint": tint, "halfway": halfway,
		"exit": [there - ahead * 0.7, there.lerp(out, 0.4), out],
		"exit_gate": [there + Vector3.UP * walk_size.y * 0.92, ahead, walk_size],
		"exit_cut": Vector4(-ahead.x, 0.0, -ahead.z, -ahead.dot(there)), "exit_speed": ahead * 2.0})
	return true

## Ends a crossing halfway, when something else has moved the runner.
func stop() -> void:
	if not busy:
		return
	_in.fold(0.2)
	_out.fold(0.2)
	_release(Vector3.ZERO)

func _start(seconds: float, path: Array[Vector3]) -> void:
	busy = true
	went_through = false
	_leaving = false
	_clock = 0.0
	_seconds = seconds
	_path = path
	_runner.carried = true
	_play(OPEN_SOUND)
	started.emit()

func _physics_process(delta: float) -> void:
	if not busy:
		return
	_clock += delta
	var t := clampf(_clock / _seconds, 0.0, 1.0)
	var before := _runner.global_position
	if not _leaving:
		_runner.global_position = _along(t * t * 0.55 + t * 0.45)
		_cut(_plan.cut)
		_veil.show_crossing(t * t, smoothstep(0.74, 1.0, t), _plan.tint)
		_camera.pull = t * t
		_camera.dive = smoothstep(0.0, 0.55, t) if _plan.dive else 0.0
		if t >= 1.0:
			_cross()
			return
	else:
		# Falls quickly out of an opening overhead, walks calmly out of a rift.
		_runner.global_position = _along(t * (0.4 + 0.6 * t) if _plan.exit_speed.y < 0.0 else t)
		_cut(_plan.exit_cut)
		_veil.show_crossing((1.0 - t) * (1.0 - t), 1.0 - smoothstep(0.0, 0.34, t), _plan.tint)
		_camera.pull = 0.0
		_camera.dive = 0.0
		if t >= 1.0:
			_out.fold(0.35)
			_release(_plan.exit_speed)
			if not _plan.turn:
				caught.emit()
			return
	var speed := (_runner.global_position - before) / maxf(delta, 0.001)
	_runner.velocity = speed
	_runner.ground_speed = Vector2(speed.x, speed.z).length() if _runner.mode == RunnerMotor.Mode.GROUND else 0.0
	if _runner.ground_speed > 0.5:
		var heading := atan2(-speed.x, -speed.z)
		_runner.visual.rotation.y = lerp_angle(_runner.visual.rotation.y, heading, 1.0 - exp(-14.0 * delta))

func _cross() -> void:
	went_through = true
	_leaving = true
	_clock = 0.0
	_seconds = leave_seconds * _plan.get("slowness", 1.0)
	_in.fold(0.25)
	_play(CROSS_SOUND)
	if (_plan.halfway as Callable).is_valid():
		(_plan.halfway as Callable).call()
	_path.assign(_plan.exit)
	_own_move = true
	_runner.place_at(_path[0], _plan.heading)
	_own_move = false
	_runner.secure(_plan.to)
	_runner.mode = RunnerMotor.Mode.AIR if _plan.exit_speed.y < 0.0 else RunnerMotor.Mode.GROUND
	if _plan.turn:
		_camera.face(Vector3.FORWARD.rotated(Vector3.UP, _plan.heading))
	_camera.settle(_plan.to)
	_cut(_plan.exit_cut)
	_out.unfold(_plan.exit_gate[0], _plan.exit_gate[1], _plan.exit_gate[2], 0.18, _plan.turn)
	_out.burst()
	if _plan.turn and _plan.tint != NULL_LIGHT:
		ArcaneShow.play("rift_arrival", _plan.to, 0.95, Vector3.RIGHT.rotated(Vector3.UP, _plan.heading), _colors, Vector3.UP, true)
	_play(ARRIVE_SOUND, 0.16)

func _release(speed: Vector3) -> void:
	busy = false
	_runner.carried = false
	_runner.velocity = speed
	_cut(Vector4.ZERO)
	_veil.show_crossing(0.0, 0.0, LIGHT)
	_camera.pull = 0.0
	_camera.dive = 0.0
	finished.emit()

## Where to come out above this spot. Below a roof the runner rises out of the
## ground instead.
func _drop_onto(spot: Vector3) -> Dictionary:
	var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.4, spot + Vector3.UP * (drop_height + BODY), _runner.collision_mask)
	ray.exclude = [_runner.get_rid()]
	if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
		var opening := spot + Vector3.UP * drop_height
		return {"exit": [opening, spot.lerp(opening, 0.6), spot + Vector3.UP * 0.35],
			"exit_gate": [opening, Vector3.DOWN, fall_size], "exit_cut": Vector4(0, 1, 0, opening.y), "exit_speed": Vector3.DOWN * 4.0}
	return {"exit": [spot + Vector3.DOWN * BODY, spot + Vector3.DOWN * 0.5, spot],
		"exit_gate": [spot + Vector3.UP * 0.03, Vector3.UP, fall_size], "exit_cut": Vector4(0, -1, 0, -spot.y), "exit_speed": Vector3.ZERO}

## Islands widen below their edge here and there. The opening stays outside.
func _clear_of_rock(at: Vector3) -> Vector3:
	var point := Vector2(at.x, at.z)
	var isle := ValleyGround.isle_at(point)
	if isle.id == NightLayout.ID:
		# There is no rock left below that one.
		return at
	var inside := isle.margin(point) + fall_size.x * 0.8
	if inside <= 0.0 or at.y < isle.lift - isle.depth - 2.0:
		return at
	var outward := (point - isle.center).normalized() * inside
	return at + Vector3(outward.x, 0.0, outward.y)

func _along(t: float) -> Vector3:
	return _path[0].lerp(_path[1], t).lerp(_path[1].lerp(_path[2], t), t)

## Nothing of the runner shows behind an opening.
func _cut(plane: Vector4) -> void:
	for body in _bodies:
		body.set_instance_shader_parameter(&"cut", plane)
	var neck := _runner.global_position + Vector3.UP * 1.45
	_runner.mark.visible = Vector3(plane.x, plane.y, plane.z).dot(neck) <= plane.w or plane == Vector4.ZERO

func _play(stream: AudioStream, delay := 0.0) -> void:
	if delay > 0.0:
		get_tree().create_timer(delay, false).timeout.connect(_play.bind(stream))
		return
	_sound.stream = stream
	_sound.pitch_scale = randf_range(0.95, 1.06)
	_sound.play()
