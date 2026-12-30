class_name StoryPage
extends VBoxContainer
## The Story tab of the Field guide: every chapter so far, what was done in it
## and what comes next. A chapter that has not begun keeps its name to itself.

const DONE := GameTheme.MINT
const NOW := GameTheme.HONEY

var _hud: GameHUD
var _guide: StoryGuide
var _line: Storyline
var _list := VBoxContainer.new()
var _detail: VBoxContainer
var _picked := 0

func setup(guide: StoryGuide, hud: GameHUD) -> void:
	_guide = guide
	_line = guide.line
	_hud = hud
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	add_child(row)
	_list.add_theme_constant_override("separation", 7)
	_list.custom_minimum_size.x = 316.0
	row.add_child(_list)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(571.0, 392.0)
	panel.add_theme_stylebox_override("panel", GameTheme.card(TrailJournal.BASE, TrailJournal.OUTLINE, 8, 18, 14))
	row.add_child(panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 6)
	panel.add_child(_detail)
	_picked = _line.current().number
	_fill_list()
	_show(_picked)

func _fill_list() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for chapter in _line.chapters:
		var known := _known(chapter)
		var button := RuneButton.new()
		button.text = "%s   %s" % [chapter.numeral(), chapter.title if known else "?"]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 46.0
		button.add_theme_font_override("font", GameTheme.strong_font())
		button.add_theme_font_size_override("font_size", 18)
		button.disabled = not known
		var tone := GameTheme.IVORY
		if chapter.is_done():
			tone = DONE
		elif chapter == _line.current():
			tone = NOW
		button.add_theme_color_override("font_color", tone)
		if chapter.number == _picked:
			button.add_theme_stylebox_override("normal", GameTheme.card(Color("#243a5c"), Color(GameTheme.HONEY, 0.65), 7, 18, 10))
		button.pressed.connect(func() -> void:
			_hud.play_ui()
			_picked = chapter.number
			_fill_list()
			_show(chapter.number))
		_list.add_child(button)

## What is still to be written shows up once everything before it is over.
func _known(chapter: Storyline.Chapter) -> bool:
	if chapter.later:
		return chapter.after.all(func(number: int) -> bool: return _line.chapter(number).is_done())
	return _line.is_open(chapter) or chapter.is_done()

func _show(number: int) -> void:
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var chapter := _line.chapter(number)
	_detail.add_child(GameTheme.text("CHAPTER %s" % chapter.numeral(), 14, GameTheme.HONEY, true))
	_detail.add_child(GameTheme.text(chapter.title, 28, GameTheme.IVORY, true))
	_detail.add_child(_paragraph(chapter.line, 17, GameTheme.MUTED))
	_detail.add_child(OrnateRule.new())
	if chapter.later:
		_detail.add_child(_paragraph("This is as far as the story has been written. Missions, trials and Wellspring go on for as long as you like.", 17, GameTheme.IVORY))
		return
	var ahead := 0
	var next := chapter.next()
	for step in chapter.steps:
		if step.is_done() or step == next:
			_detail.add_child(_step_line(step, step == next))
		else:
			ahead += 1
	if ahead > 0:
		_detail.add_child(GameTheme.text("And %s after that." % ("one more thing" if ahead == 1 else "%s more things" % MissionPanel.NUMBERS[ahead].to_lower()), 15, Color(GameTheme.MUTED, 0.75)))
	if chapter.is_done():
		_detail.add_child(GameTheme.text("This chapter is over.", 16, DONE, true))
	elif chapter != _line.current():
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_detail.add_child(space)
		var follow := _hud.add_button("Follow this chapter", _detail, func() -> void:
			_line.follow(chapter)
			_guide.refresh()
			_fill_list()
			_show(number))
		follow.name = "Follow"

func _step_line(step: Storyline.Step, now: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var gem := Control.new()
	gem.custom_minimum_size = Vector2(20.0, 26.0)
	gem.draw.connect(func() -> void:
		var middle := Vector2(10.0, 13.0)
		OrnateFrame.stone(gem, middle, 8.5, Color(NOW if now else DONE, 0.9))
		OrnateFrame.stone(gem, middle, 6.3, GameTheme.WELL if now else Color("#2c6d66"))
		if now:
			OrnateFrame.stone(gem, middle, 3.0, NOW))
	row.add_child(gem)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", -1)
	row.add_child(words)
	var title := step.words
	var amount := step.amount()
	if now and amount.y > 0:
		title += "   ·   %d of %d" % [amount.x, amount.y]
	words.add_child(_paragraph(title, 18, GameTheme.IVORY if now else GameTheme.MUTED, now))
	if now and not step.tip.is_empty():
		words.add_child(_paragraph(step.tip, 15, GameTheme.MINT))
	return row

func _paragraph(value: String, points: int, tint: Color, display := false) -> Label:
	var label := GameTheme.text(value, points, tint, display)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
