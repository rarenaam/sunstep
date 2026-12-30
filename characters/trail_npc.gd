class_name TrailNPC
extends Node3D

@export var profile: NpcProfile
@export_range(1.0, 12.0) var name_range := 5.2

@onready var model: RunnerAnimator = $Animator
@onready var target: InteractionTarget = $InteractionTarget
@onready var badge: Label3D = $Role
@onready var body: StaticBody3D = $Body

## During a scene nobody has a name above the head.
static var nameless := false

var watcher: Node3D
## Somebody who walks around. Everybody else stays where they are.
var stroll: Stroll
var _opacity := 0.0
var _rest_yaw := 0.0
var _idle_tick := 0.0
var _cold_shoulder := 0.0
var _change: Tween
var _words: Label3D
var _calling: Tween

func _enter_tree() -> void:
	if profile != null:
		var animator := $Animator as RunnerAnimator
		animator.outfit = profile.outfit
		animator.look = profile.look
		animator.idle_offset = profile.idle_offset

func _ready() -> void:
	_rest_yaw = rotation.y
	if profile == null:
		return
	target.title = profile.role
	target.speaker = profile.speaker
	target.message = profile.message
	target.accent = profile.color
	badge.text = profile.role
	badge.modulate = Color(profile.color, 0.0)
	badge.outline_modulate = Color(0.055, 0.14, 0.13, 0.0)
	_grow(profile.size, profile.head)

## A child or an old man out of the same skeleton.
func _grow(size: float, head: float) -> void:
	model.stoop = profile.stoop
	if size == 1.0 and head == 1.0:
		return
	model.scale = Vector3.ONE * size
	model.skeleton.set_bone_pose_scale(model.bone(3), Vector3.ONE * head)
	badge.position.y *= size * 1.04
	var shape := CapsuleShape3D.new()
	shape.radius = 0.29 * size
	shape.height = 1.69 * size
	$Body/Shape.shape = shape
	$Body/Shape.position.y = 0.845 * size

## Comes out of a rift or disappears into it: a body that narrows into light.
func fade(shown: bool, seconds: float) -> void:
	if _change != null and _change.is_valid():
		_change.kill()
	# Nobody bumps into somebody who has left.
	body.process_mode = Node.PROCESS_MODE_INHERIT if shown else Node.PROCESS_MODE_DISABLED
	var to := (Vector3.ONE if shown else Vector3(0.04, 1.12, 0.04)) * (profile.size if profile != null else 1.0)
	if seconds <= 0.0:
		model.scale = to
		model.visible = shown
		return
	model.visible = true
	_change = create_tween()
	_change.tween_property(model, "scale", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if shown else Tween.EASE_IN)
	if not shown:
		_change.tween_callback(model.hide)

func is_here() -> bool:
	return model.visible

## Whether nothing solid is in the way of one step to the side.
func has_room(way: Vector2) -> bool:
	var from := body.global_transform.translated(Vector3.UP * 0.34)
	return not body.test_move(from, Vector3(way.x, 0.0, way.y))

func set_rest(yaw: float) -> void:
	rotation.y = yaw
	_rest_yaw = yaw

## A few words above the head for whoever comes by.
func call_out(words: String, seconds := 3.2) -> void:
	if _words == null:
		_words = badge.duplicate() as Label3D
		_words.name = "Words"
		_words.position.y = badge.position.y + 0.24
		_words.font_size = 46
		_words.modulate = Color(1.0, 0.97, 0.90, 0.0)
		add_child(_words)
	if _calling != null and _calling.is_valid():
		_calling.kill()
	_words.text = words
	_words.show()
	_calling = create_tween().set_trans(Tween.TRANS_SINE)
	_calling.tween_method(_show_words, _words.modulate.a, 1.0, 0.25)
	_calling.tween_interval(seconds)
	_calling.tween_method(_show_words, 1.0, 0.0, 0.6)
	_calling.tween_callback(_words.hide)

func _show_words(share: float) -> void:
	_words.modulate.a = share
	_words.outline_modulate.a = share * 0.92

## Shows visitors his back for a while.
func turn_away(seconds: float) -> void:
	_cold_shoulder = seconds

func is_turned_away() -> bool:
	return _cold_shoulder > 0.0

func _process(delta: float) -> void:
	if not is_instance_valid(watcher) or profile == null:
		return
	_cold_shoulder = maxf(0.0, _cold_shoulder - delta)
	var offset := watcher.global_position - global_position
	var close := offset.length_squared() < name_range * name_range
	_opacity = move_toward(_opacity, 1.0 if close and not nameless else 0.0, delta * 4.8)
	badge.visible = _opacity > 0.01
	badge.modulate.a = _opacity
	badge.outline_modulate.a = _opacity * 0.92

	_idle_tick += delta
	if stroll != null and not is_turned_away():
		_walk_around(delta, offset)
		return
	var wanted_yaw := _rest_yaw
	if close:
		wanted_yaw = atan2(-offset.x, -offset.z) + (PI * 0.86 if is_turned_away() else 0.0)
	rotation.y = lerp_angle(rotation.y, wanted_yaw, 1.0 - exp(-3.6 * delta))
	if offset.length_squared() < 450.0 or _idle_tick > 0.098:
		model.animate(RunnerAnimator.Clip.IDLE, 0.0, 0.0, 0.0, _idle_tick)
		_idle_tick = 0.0

## How the runner moves. Somebody who stands against a person and pushes gets
## the road as well.
func _coming(offset: Vector3) -> Vector3:
	var runner := watcher as RunnerMotor
	if runner == null:
		return Vector3.ZERO
	return runner.wish * 4.0 if offset.length_squared() < 0.6 and runner.velocity.length_squared() < 9.0 else runner.velocity

## Far away a few steps per second are enough.
func _walk_around(delta: float, offset: Vector3) -> void:
	var far := offset.length_squared()
	if far > 1600.0 and _idle_tick < (0.2 if far > 6400.0 else 0.066):
		return
	delta = minf(_idle_tick, 0.25)
	_idle_tick = 0.0
	rotation.y = stroll.step(delta, offset, _coming(offset))
	target.passing = 0.0 if stroll.is_home() else stroll.modesty
	_rest_yaw = rotation.y
	if far > 8100.0:
		return
	var pace := stroll.speed / profile.size
	var clip := RunnerAnimator.Clip.IDLE
	if pace > 2.6:
		clip = RunnerAnimator.Clip.RUN
	elif pace > 0.15:
		clip = RunnerAnimator.Clip.WALK
	model.tending = 1.0 if stroll.tending and stroll.is_alone() else 0.0
	model.animate(clip, pace, 0.0, stroll.turn_rate, delta)
