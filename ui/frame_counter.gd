class_name FrameCounter
extends Label
## Frames per second in the corner, for whoever turns it on in the settings.
## The slowest frame stands next to it, because one long frame is what you feel.

const EVERY := 0.5

var quality: PictureQuality
var _frames := 0
var _time := 0.0
var _slowest := 0.0

func _init() -> void:
	name = "FrameCounter"
	position = Vector2(33, 7)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_font_size_override("font_size", 14)
	add_theme_color_override("font_color", GameTheme.HONEY)
	add_theme_color_override("font_outline_color", Color(0.03, 0.08, 0.07, 0.9))
	add_theme_constant_override("outline_size", 5)
	turn(false)

func turn(on: bool) -> void:
	visible = on
	set_process(on)
	_frames = 0
	_time = 0.0
	_slowest = 0.0

func _process(delta: float) -> void:
	_frames += 1
	_time += delta
	_slowest = maxf(_slowest, delta)
	if _time < EVERY:
		return
	text = "%d fps   slowest frame %.0f ms   %s" % [roundi(_frames / _time), _slowest * 1000.0, PictureQuality.NAMES[quality.level]]
	turn(true)
