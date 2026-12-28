class_name TrailNPC
extends Node3D

@export var profile: NpcProfile
@export_range(1.0, 12.0) var name_range := 5.2

@onready var model: RunnerAnimator = $Animator
@onready var target: InteractionTarget = $InteractionTarget
@onready var badge: Label3D = $Role

var watcher: Node3D
var _opacity := 0.0
var _rest_yaw := 0.0
var _idle_tick := 0.0
var _cold_shoulder := 0.0
var _change: Tween

func _enter_tree() -> void:
	if profile != null:
		var animator := $Animator as RunnerAnimator
		animator.outfit = profile.outfit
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

## Comes out of a rift or disappears into it: a body that narrows into light.
func fade(shown: bool, seconds: float) -> void:
	if _change != null and _change.is_valid():
		_change.kill()
	var to := Vector3.ONE if shown else Vector3(0.04, 1.12, 0.04)
	if seconds <= 0.0:
		model.scale = to
		model.visible = shown
		return
	model.visible = true
	_change = create_tween()
	_change.tween_property(model, "scale", to, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT if shown else Tween.EASE_IN)
	if not shown:
		_change.tween_callback(model.hide)

func set_rest(yaw: float) -> void:
	rotation.y = yaw
	_rest_yaw = yaw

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
	_opacity = move_toward(_opacity, 1.0 if close else 0.0, delta * 4.8)
	badge.visible = _opacity > 0.01
	badge.modulate.a = _opacity
	badge.outline_modulate.a = _opacity * 0.92

	var wanted_yaw := _rest_yaw
	if close:
		wanted_yaw = atan2(-offset.x, -offset.z) + (PI * 0.86 if is_turned_away() else 0.0)
	rotation.y = lerp_angle(rotation.y, wanted_yaw, 1.0 - exp(-3.6 * delta))
	_idle_tick += delta
	if offset.length_squared() < 450.0 or _idle_tick > 0.098:
		model.animate(RunnerAnimator.Clip.IDLE, 0.0, 0.0, 0.0, _idle_tick)
		_idle_tick = 0.0
