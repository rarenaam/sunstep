class_name ArcaneRing
extends ColorRect
## Turning rings of runes, with room for an icon in the middle.

const DRAWING := preload("res://shaders/arcane_ring.gdshader")
const RUNES := preload("res://assets/textures/runes.png")

var _finish := ShaderMaterial.new()
var _icon := TextureRect.new()

static func make(side: float, picture: Texture2D = null, share := 0.60) -> ArcaneRing:
	var ring := ArcaneRing.new()
	ring.custom_minimum_size = Vector2(side, side)
	ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ring._icon.texture = picture
	var room := (1.0 - share) * 0.5
	ring._icon.anchor_left = room
	ring._icon.anchor_top = room
	ring._icon.anchor_right = 1.0 - room
	ring._icon.anchor_bottom = 1.0 - room
	return ring

func _init() -> void:
	_finish.shader = DRAWING
	_finish.set_shader_parameter("runes", RUNES)
	material = _finish
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)

func draw_in(seconds: float) -> void:
	_finish.set_shader_parameter("open", 0.0)
	create_tween().tween_method(_open, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)

func shade(amount: float) -> void:
	_finish.set_shader_parameter("strength", amount)
	_icon.modulate = Color(1, 1, 1).lerp(Color(0.34, 0.33, 0.45), 1.0 - amount)

func _open(value: float) -> void:
	_finish.set_shader_parameter("open", value)
