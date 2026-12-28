class_name RiftVeil
extends ColorRect
## What the player sees of passing through a rift. Without motion effects it is
## only a soft fade.

const BEND := preload("res://shaders/rift_veil.gdshader")

var settings: SunskipPreferences
var _finish := ShaderMaterial.new()

func _init() -> void:
	_finish.shader = BEND
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	hide()

## The violet rift takes the world apart instead of only bending it.
var dust := false

func show_crossing(bend: float, cover: float, tint: Color) -> void:
	visible = bend > 0.004 or cover > 0.004
	if not visible:
		return
	if settings != null and not settings.motion:
		material = null
		color = Color(tint, cover)
		return
	material = _finish
	color = Color.WHITE
	_finish.set_shader_parameter("bend", bend)
	_finish.set_shader_parameter("cover", cover)
	_finish.set_shader_parameter("dust", bend if dust else 0.0)
	_finish.set_shader_parameter("light", tint)
	_finish.set_shader_parameter("deep", Color("#5a2fae") if dust else Color("#2873f2").lerp(tint, 0.15) if tint.get_luminance() > 0.4 else Color("#4a2a86"))
