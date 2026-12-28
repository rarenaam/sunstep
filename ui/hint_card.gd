class_name HintCard
extends CenterContainer
## One short tip at the top of the screen, with the keys it is about. A check
## mark shows when the runner has done it.

const NEW_SOUND := preload("res://assets/audio/hint.wav")
const DONE_SOUND := preload("res://assets/audio/hint_done.wav")
const TOP := 28.0
const SLIDE := 18.0
## How long the check mark stays.
const PRAISE := 0.9

var _card: PanelContainer
var _row: HBoxContainer
var _motion: Tween
var _voice := AudioStreamPlayer.new()
var _check := Control.new()
var _done := 0.0

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_place(-SLIDE)
	_card = PanelContainer.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", GameTheme.card(Color(GameTheme.PANEL, 0.86), GameTheme.EDGE, 9, 20, 10))
	add_child(_card)
	_row = HBoxContainer.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_row.add_theme_constant_override("separation", 10)
	_card.add_child(_row)
	_check.custom_minimum_size = Vector2(24, 24)
	_check.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_check.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_check.draw.connect(_draw_check)
	_voice.bus = &"Effects"
	_voice.volume_db = -14.0
	add_child(_voice)
	hide()

func present(keys: Array, words: String) -> void:
	for child in _row.get_children():
		_row.remove_child(child)
		if child != _check:
			child.queue_free()
	_done = 0.0
	_row.add_child(_check)
	for key: String in keys:
		_row.add_child(GameTheme.key(key))
	_row.add_child(GameTheme.text(words, 19, GameTheme.IVORY))
	_play(NEW_SOUND)
	show()
	modulate.a = 0.0
	_animate(0.0, 1.0, 0.35)

func complete() -> void:
	_play(DONE_SOUND)
	_animate(0.0, 1.0, 0.1)
	_motion.parallel().tween_method(_fill, 0.0, 1.0, 0.3)
	_motion.tween_interval(PRAISE)
	_leave()

func dismiss() -> void:
	if not visible:
		return
	_animate(position.y - TOP, modulate.a, 0.01)
	_leave()

func _leave() -> void:
	_motion.tween_property(self, "modulate:a", 0.0, 0.3)
	_motion.parallel().tween_method(_place, 0.0, -SLIDE, 0.3)
	_motion.tween_callback(hide)

func _animate(shift: float, opacity: float, seconds: float) -> void:
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_motion.tween_property(self, "modulate:a", opacity, seconds)
	_motion.parallel().tween_method(_place, position.y - TOP, shift, seconds)

func _place(shift: float) -> void:
	offset_top = TOP + shift
	offset_bottom = TOP + shift

func _fill(share: float) -> void:
	_done = share
	_check.queue_redraw()

func _play(stream: AudioStream) -> void:
	_voice.stream = stream
	_voice.play()

func _draw_check() -> void:
	var middle := _check.size * 0.5
	OrnateFrame.stone(_check, middle, 11.0, Color(GameTheme.HONEY, 0.85).lerp(GameTheme.MINT, _done))
	OrnateFrame.stone(_check, middle, 8.5, GameTheme.WELL.lerp(Color("#2c6d66"), _done))
	if _done <= 0.0:
		OrnateFrame.stone(_check, middle, 3.5, GameTheme.HONEY)
		return
	var tip := middle + Vector2(-1.0, 3.5)
	_check.draw_polyline([middle + Vector2(-4.5, 0.0), tip, tip + Vector2(6.0, -7.5) * _done], Color.WHITE, 2.4, true)
