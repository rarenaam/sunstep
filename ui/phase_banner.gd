class_name PhaseBanner
extends CenterContainer
## Tells the runner that the mark has taken a new shape, without stopping the game.

const SECONDS := 6.5

var _hud: GameHUD
var _card := PanelContainer.new()
var _motion: Tween

func setup(hud: GameHUD) -> void:
	_hud = hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	offset_top = 74
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_theme_stylebox_override("panel", GameTheme.card(Color(MarkEmblem.NIGHT, 0.93), Color(MarkEmblem.LINE, 0.55), 10, 26, 14))
	add_child(_card)
	hide()

func is_busy() -> bool:
	return visible

func clear() -> void:
	if _motion and _motion.is_valid():
		_motion.kill()
	hide()

func announce(phase: int, gifts: Array[String]) -> void:
	for child in _card.get_children():
		child.queue_free()
	var info := AstralPath.info(phase)
	var row := _hud.make_row(22)
	_card.add_child(row)
	var emblem := MarkEmblem.make(128, phase)
	row.add_child(emblem)
	var words := _hud.make_stack(3)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(_hud.make_text("PHASE " + AstralPath.numeral(phase), 15, MarkEmblem.LINE, true))
	words.add_child(_hud.make_text(info.name, 38, Color.WHITE, true))
	var story := _hud.make_text(info.text, 17, MarkEmblem.PALE)
	story.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story.custom_minimum_size.x = 430.0
	words.add_child(story)
	if not gifts.is_empty():
		words.add_child(_hud.make_text("New   ·   " + ", ".join(gifts), 18, GameTheme.HONEY, true))
	show()
	emblem.pulse(4)
	modulate.a = 0.0
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	_motion.tween_property(self, "modulate:a", 1.0, 0.45)
	_motion.tween_interval(SECONDS)
	_motion.tween_property(self, "modulate:a", 0.0, 0.7)
	_motion.tween_callback(hide)
