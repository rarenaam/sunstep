class_name MarkEmblem
extends ColorRect
## The mark as a picture on pages and panels.

const DRAWING := preload("res://shaders/mark_emblem.gdshader")
const NIGHT := Color("#101f36")
const LINE := Color("#50d4ff")
const PALE := Color("#c0e8ff")

var _finish := ShaderMaterial.new()
var _motion: Tween

static func make(side: float, phase: int, span := 2.6) -> MarkEmblem:
	var emblem := MarkEmblem.new()
	emblem.custom_minimum_size = Vector2(side, side)
	emblem._finish.set_shader_parameter("span", span)
	emblem.show_phase(phase)
	return emblem

func _init() -> void:
	_finish.shader = DRAWING
	material = _finish
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER

func show_phase(phase: int) -> void:
	AstralPath.paint(_finish, phase)

## A form that is still out of reach.
func dim(amount: float) -> void:
	_finish.set_shader_parameter("shade", amount)

func pulse(times := 1) -> void:
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	for i in times:
		_motion.tween_method(_send, 0.0, 1.0, 0.75)
	_motion.tween_callback(_send.bind(1.0))

func _send(progress: float) -> void:
	_finish.set_shader_parameter("waves", Vector2(progress, 1.0))
	_finish.set_shader_parameter("bloom", 0.55 * (1.0 - progress))
