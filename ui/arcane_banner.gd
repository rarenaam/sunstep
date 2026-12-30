class_name ArcaneBanner
extends CenterContainer
## Great moments of magic: the awakening, a new Mastery level, a new ability.
## Several at once wait for their turn.

var _hud: GameHUD
var _box := VBoxContainer.new()
var _queue: Array[Array] = []
var _motion: Tween

func setup(hud: GameHUD) -> void:
	_hud = hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = 92
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.add_theme_constant_override("separation", 0)
	add_child(_box)
	hide()

func is_busy() -> bool:
	return visible

func announce(title: String, line: String, picture: Texture2D, seconds: float, delay := 0.0) -> void:
	_queue.append([title, line, picture, seconds, delay])
	if not visible:
		_next()

## Nothing more to tell.
func clear() -> void:
	_queue.clear()
	if _motion and _motion.is_valid():
		_motion.kill()
	hide()

func _next() -> void:
	if _queue.is_empty():
		hide()
		return
	var news: Array = _queue.pop_front()
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	if news[2] != null:
		var ring := ArcaneRing.make(196.0, news[2])
		_box.add_child(ring)
		ring.draw_in(1.3)
	for part: Array in [[news[0], 54 if news[2] != null else 44, Color("#f3e8ff"), true], [news[1], 22, CinemaBars.VIOLET, false]]:
		var label := GameTheme.text(part[0], part[1], part[2], part[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_shadow_color", Color(0.05, 0.01, 0.13, 0.85))
		label.add_theme_constant_override("shadow_offset_y", 2)
		label.add_theme_constant_override("shadow_outline_size", 14)
		_box.add_child(label)
	var rule := OrnateRule.new()
	rule.tint = CinemaBars.VIOLET
	rule.strength = 0.85
	rule.custom_minimum_size = Vector2(420, 14)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.add_child(rule)
	_box.move_child(rule, _box.get_child_count() - 2)
	show()
	modulate.a = 0.0
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_motion.tween_interval(maxf(news[4], 0.01))
	_motion.tween_property(self, "modulate:a", 1.0, 0.6)
	_motion.tween_interval(news[3])
	_motion.tween_property(self, "modulate:a", 0.0, 0.6)
	_motion.tween_callback(_next)
