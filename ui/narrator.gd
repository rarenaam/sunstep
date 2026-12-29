class_name Narrator
extends Control
## The voice that tells the story: a line below the picture, or a line on a
## black screen while a small blue light grows.

## Every line on the black screen has been said.
signal over

const SECONDS := 3.0
const LIGHT := Color("#58c4ff")

var telling := false
var _lines: Array = []
var _clock := 0.0
var _shown := -1
var _dark := 0.0
var _wanted_dark := 0.0
var _line: Label
var _voice: Tween
var _pulse := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_line = GameTheme.text("", 27, GameTheme.IVORY)
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.06, 0.95))
	_line.add_theme_constant_override("shadow_offset_y", 2)
	_line.add_theme_constant_override("shadow_outline_size", 14)
	add_child(_line)
	_line.modulate.a = 0.0

## A line in the lower part of the picture. It goes away by itself.
func say(words: String, seconds := 3.0) -> void:
	_set_height(0.795)
	_speak(words, seconds)

func hush() -> void:
	if _voice != null and _voice.is_valid():
		_voice.kill()
	_line.modulate.a = 0.0

## Black, with one line after another.
func tell(lines: Array) -> void:
	_lines = lines
	telling = true
	_clock = -0.7
	_shown = -1
	_dark = 1.0
	_wanted_dark = 1.0
	show()
	queue_redraw()

## The black opens onto the picture.
func open(at_once := false) -> void:
	telling = false
	_wanted_dark = 0.0
	if at_once:
		_dark = 0.0
		queue_redraw()

func skip() -> void:
	if telling:
		hush()
		_end()

func _end() -> void:
	open()
	over.emit()

func _set_height(share: float) -> void:
	_line.set_anchors_preset(Control.PRESET_FULL_RECT)
	_line.anchor_left = 0.16
	_line.anchor_right = 0.84
	_line.anchor_top = share
	_line.anchor_bottom = share
	_line.offset_left = 0
	_line.offset_right = 0
	_line.offset_top = 0
	_line.offset_bottom = 0

func _speak(words: String, seconds: float) -> void:
	hush()
	_line.text = words
	_voice = create_tween().set_trans(Tween.TRANS_SINE)
	_voice.tween_property(_line, "modulate:a", 1.0, 0.45)
	_voice.tween_interval(maxf(0.2, seconds - 0.95))
	_voice.tween_property(_line, "modulate:a", 0.0, 0.5)

func _process(delta: float) -> void:
	if telling:
		_clock += delta
		var now := floori(_clock / SECONDS)
		if now >= _lines.size():
			_end()
		elif now != _shown and _clock >= 0.0:
			_shown = now
			_pulse = 1.0
			_set_height(0.62)
			_speak(_lines[now], SECONDS)
	if _dark != _wanted_dark or _dark > 0.0:
		_dark = move_toward(_dark, _wanted_dark, delta * 0.7)
		_pulse = move_toward(_pulse, 0.0, delta * 0.8)
		queue_redraw()

func _draw() -> void:
	if _dark <= 0.0:
		return
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.006, 0.008, 0.018, smoothstep(0.0, 1.0, _dark)))
	if _clock <= 0.0:
		return
	# The mark, from a dot to something that can no longer be hidden.
	var grown := clampf(_clock / (SECONDS * maxf(1.0, _lines.size())), 0.0, 1.0)
	var middle := Vector2(size.x * 0.5, size.y * 0.42)
	var radius := size.y * lerpf(0.006, 0.030, grown) * (1.0 + 0.22 * _pulse * _pulse)
	var shown := _dark * smoothstep(0.0, 1.6, _clock)
	for ring in 14:
		var out := 1.0 + ring * ring * 0.11
		draw_circle(middle, radius * out, Color(LIGHT, shown * 0.05 * (1.0 + _pulse) * (1.0 - ring / 14.0)))
	draw_circle(middle, radius, Color(LIGHT, shown), true, -1.0, true)
	draw_circle(middle, radius * 0.62, Color(0.86, 0.97, 1.0, shown), true, -1.0, true)
	if grown > 0.45:
		# Towards the end the first lines of the mark reach out of the dot.
		var reach := smoothstep(0.45, 1.0, grown)
		for side in 3:
			var way := Vector2.UP.rotated(side * TAU / 3.0)
			draw_line(middle + way * radius * 1.5, middle + way * radius * (1.5 + 1.3 * reach), Color(LIGHT, shown * reach), maxf(1.5, radius * 0.22), true)
