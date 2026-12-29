class_name CinemaBars
extends Control
## Dark bars above and below the picture during a scene, and the name of a
## place in large letters.

const VIOLET := Color("#c9a4ff")
const TALL := 0.105

var _share := 0.0
var _wanted := 0.0
var _title: Label
var _line: Label
var _rule := OrnateRule.new()
var _words := VBoxContainer.new()
var _skip: HBoxContainer
var _motion: Tween

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _ready() -> void:
	_words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_theme_constant_override("separation", 4)
	add_child(_words)
	_words.set_anchors_and_offsets_preset(Control.PRESET_HCENTER_WIDE)
	_words.anchor_left = 0.0
	_words.anchor_right = 1.0
	_words.offset_top = -210
	_title = GameTheme.text("", 86, Color("#f3e8ff"), true)
	_line = GameTheme.text("", 27, VIOLET)
	for label: Label in [_title, _line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", Color(0.05, 0.01, 0.13, 0.85))
		label.add_theme_constant_override("shadow_offset_y", 3)
		label.add_theme_constant_override("shadow_outline_size", 16)
		_words.add_child(label)
	_rule.tint = VIOLET
	_rule.strength = 0.9
	_rule.custom_minimum_size = Vector2(560, 16)
	_rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_words.add_child(_rule)
	_words.move_child(_rule, 1)
	_words.hide()
	_skip = HBoxContainer.new()
	_skip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip.add_theme_constant_override("separation", 8)
	_skip.add_child(GameTheme.key("E"))
	_skip.add_child(GameTheme.text("Skip", 16, GameTheme.MUTED))
	add_child(_skip)
	_skip.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_skip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_skip.position -= Vector2(34, 24)
	_skip.modulate.a = 0.0

func turn(on: bool) -> void:
	_wanted = 1.0 if on else 0.0

func show_title(title: String, line: String, tone := VIOLET) -> void:
	if _motion and _motion.is_valid():
		_motion.kill()
	if title.is_empty():
		_words.hide()
		return
	_title.text = title
	_line.text = line
	_line.add_theme_color_override("font_color", tone.lightened(0.45))
	_rule.tint = tone
	_rule.queue_redraw()
	_words.show()
	_title.modulate.a = 0.0
	_line.modulate.a = 0.0
	_words.modulate.a = 1.0
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_property(_title, "modulate:a", 1.0, 1.1)
	_motion.tween_property(_line, "modulate:a", 1.0, 0.8)
	_motion.tween_interval(2.3)
	_motion.tween_property(_words, "modulate:a", 0.0, 1.1)
	_motion.tween_callback(_words.hide)

func _process(delta: float) -> void:
	if is_equal_approx(_share, _wanted):
		return
	_share = move_toward(_share, _wanted, delta * 1.8)
	_skip.modulate.a = _share * 0.8
	queue_redraw()

func _draw() -> void:
	if _share <= 0.0:
		return
	var tall := size.y * TALL * smoothstep(0.0, 1.0, _share)
	draw_rect(Rect2(0, 0, size.x, tall), Color(0.008, 0.004, 0.02))
	draw_rect(Rect2(0, size.y - tall, size.x, tall), Color(0.008, 0.004, 0.02))
