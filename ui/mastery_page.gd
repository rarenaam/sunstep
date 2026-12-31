class_name MasteryPage
extends VBoxContainer
## The Mastery tab of the Field guide: the level, the road of all levels, and
## every ability with what it asks and how to use it. The abilities come from
## MagicRules, so a new one shows up here by itself.

const VIOLET := Color("#b48cff")
const BLUE := Color("#5fd3ff")
const NIGHT := Color("#150f2c")
const PALE := Color("#eee4ff")

enum Status { READY, LOCKED, WAITING }

var _progress: ParkourProgress
var _magic: MagicMastery
var _hud: GameHUD
var _level: Label
var _xp: Label
var _next: Label
var _bar: ProgressBar
var _road := Control.new()
var _list := HBoxContainer.new()
var _detail: VBoxContainer
var _picked := ""
var _clock := 0.0

func setup(progress: ParkourProgress, hud: GameHUD) -> void:
	_progress = progress
	_magic = progress.magic
	_hud = hud
	add_theme_constant_override("separation", 12)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 13)
	add_child(top)
	_build_level(top)
	_build_road(top)
	_build_abilities()
	_magic.changed.connect(_refresh)
	_magic.restored.connect(_refresh)
	_picked = _magic.rules.abilities[0].id
	_bar.value = 0.0
	_refresh()

static func status_of(magic: MagicMastery, ability: MagicAbility) -> Status:
	if not magic.has(ability.id) and not magic.owns(ability.id):
		return Status.LOCKED
	return Status.READY if ability.usable() else Status.WAITING

func _build_level(parent: Control) -> void:
	var card := _card(parent, 300.0)
	card.get_parent().size_flags_horizontal = Control.SIZE_FILL
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	var ring := ArcaneRing.make(118.0)
	row.add_child(ring)
	_level = GameTheme.text("", 44, Color.WHITE, true)
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ring.add_child(_level)
	_level.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var plain := CanvasItemMaterial.new()
	_level.material = plain
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 1)
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	words.add_child(GameTheme.text("MAGIC", 25, PALE, true))
	words.add_child(GameTheme.text("MASTERY", 25, PALE, true))
	words.add_child(GameTheme.text("Shared by all magic", 14, GameTheme.MUTED))
	var line := HBoxContainer.new()
	card.add_child(line)
	_xp = GameTheme.text("", 16, BLUE, true)
	_xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_xp)
	_next = GameTheme.text("", 14, GameTheme.MUTED)
	line.add_child(_next)
	_bar = RunTelemetry.meter(VIOLET)
	_bar.custom_minimum_size.y = 12.0
	card.add_child(_bar)

func _build_road(parent: Control) -> void:
	var card := _card(parent, 580.0)
	card.add_child(GameTheme.text("THE ROAD OF MASTERY", 15, GameTheme.MUTED, true))
	_road.custom_minimum_size = Vector2(540.0, 116.0)
	_road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_road.draw.connect(_draw_road)
	card.add_child(_road)
	card.add_child(GameTheme.text("Bring down the Hollow and their crystals with magic to gain Mastery XP.", 15, GameTheme.MUTED))

func _build_abilities() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 13)
	add_child(row)
	var left := _card(row, 430.0)
	left.add_child(GameTheme.text("ABILITIES", 15, GameTheme.MUTED, true))
	# More abilities than fit simply scroll sideways.
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(400.0, 158.0)
	left.add_child(scroll)
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	_detail = _card(row, 450.0)

func _refresh() -> void:
	_level.text = str(_magic.level)
	var needed := _magic.needed()
	_xp.text = "%d / %d XP" % [_magic.xp, needed] if needed > 0 else "Highest level for now"
	_next.text = "%d XP to level %d" % [needed - _magic.xp, _magic.level + 1] if needed > 0 else ""
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	for ability in _magic.rules.abilities:
		_add_ability(ability)
	_pick(_picked)

func _add_ability(ability: MagicAbility) -> void:
	var status := status_of(_magic, ability)
	var tone: Color = [BLUE, Color("#6d6490"), VIOLET][status]
	var button := RuneButton.new()
	button.custom_minimum_size = Vector2(142.0, 146.0)
	button.add_theme_stylebox_override("normal", GameTheme.card([Color("#1b2b4d"), Color("#130f22"), Color("#251a48")][status], Color(tone, 0.65), 8, 6, 6))
	button.pressed.connect(_pick.bind(ability.id))
	_list.add_child(button)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 1)
	button.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var icon := TextureRect.new()
	icon.texture = ability.emblem
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(80, 80)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.modulate = Color(0.34, 0.33, 0.46) if status == Status.LOCKED else Color.WHITE
	column.add_child(icon)
	for line: Array in [[ability.title, 17, GameTheme.IVORY if status != Status.LOCKED else GameTheme.MUTED], [["READY", _asked(ability).to_upper(), "NOT YET USABLE"][status], 12, tone.lightened(0.2)]]:
		var label := GameTheme.text(line[0], line[1], line[2], true)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)

func _asked(ability: MagicAbility) -> String:
	return "Awakening" if ability.from_awakening else "Mastery %d" % ability.mastery_level

func _pick(id: String) -> void:
	_picked = id
	var ability := _magic.rules.find(id)
	for child in _detail.get_children():
		_detail.remove_child(child)
		child.queue_free()
	var status := status_of(_magic, ability)
	var line := HBoxContainer.new()
	_detail.add_child(line)
	var title := GameTheme.text(ability.title, 24, PALE, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(GameTheme.text(["Ready to use", "Locked", "Unlocked"][status], 16, [BLUE, GameTheme.MUTED, VIOLET][status], true))
	_paragraph(ability.description, GameTheme.IVORY)
	match status:
		Status.READY:
			var keys := HBoxContainer.new()
			keys.add_theme_constant_override("separation", 8)
			_detail.add_child(keys)
			for pair: Array in ability.keys():
				keys.add_child(GameTheme.key(pair[0]))
				keys.add_child(GameTheme.text(pair[1], 16, GameTheme.MUTED))
			_paragraph(ability.facts(_magic.reach()), BLUE)
			if ability.area_level > 0 and not ability.wide_at(_magic.reach()):
				_paragraph("Mastery %d: whoever stands close to the burst feels half of it." % ability.area_level, VIOLET)
		Status.LOCKED:
			_paragraph(ability.promise, VIOLET)
			if not ability.usable():
				_paragraph("Comes to life in a later chapter.", GameTheme.MUTED)
		Status.WAITING:
			_paragraph("It is yours, but it cannot be used yet. How it works comes in a later chapter.", VIOLET)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(space)
	if _magic.awakened or _magic.lent > 0:
		_hud.add_button("Explain magic again", _detail, func() -> void: _hud.show_primer()).custom_minimum_size.y = 38.0

func _paragraph(words: String, tone: Color) -> void:
	var label := GameTheme.text(words, 16, tone)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 400.0
	_detail.add_child(label)

func _process(delta: float) -> void:
	_clock += delta
	_bar.value = lerpf(_bar.value, _magic.share(), 1.0 - exp(-5.0 * delta))
	_road.queue_redraw()

func _draw_road() -> void:
	var top := _magic.rules.top_level
	var wide := _road.size.x
	var line := 50.0
	var seat := func(level: float) -> float: return 30.0 + (level - 1.0) * (wide - 62.0) / (top - 1.0)
	var here := _magic.level + _bar.value if _magic.level < top else float(top)
	_road.draw_line(Vector2(seat.call(1), line), Vector2(seat.call(top), line), Color("#3a2f5e"), 4.0, true)
	_road.draw_line(Vector2(seat.call(1), line), Vector2(seat.call(here), line), VIOLET.lerp(BLUE, 0.3), 5.0, true)
	for level in range(1, top + 1):
		var at := Vector2(seat.call(level), line)
		var on := _magic.level >= level
		var ability := _magic.rules.reward_at(level)
		if level == 1:
			for first in _magic.rules.abilities:
				if first.from_awakening:
					ability = first
		var growth := _magic.rules.growth_at(level) if ability == null else null
		var radius := 24.0 if ability != null else (17.0 if growth != null else 10.0)
		if level == _magic.level:
			_road.draw_circle(at, radius + 6.0 + 2.0 * sin(_clock * 2.4), Color(BLUE, 0.20))
		_road.draw_circle(at, radius, Color("#1a1236"))
		_road.draw_arc(at, radius, 0.0, TAU, 40, BLUE if level == _magic.level else (VIOLET if on else Color("#4b4070")), 2.0, true)
		if ability != null:
			_road.draw_texture_rect(ability.emblem, Rect2(at - Vector2.ONE * (radius - 2.0), Vector2.ONE * (radius - 2.0) * 2.0), false, Color.WHITE if on else Color(0.42, 0.40, 0.55))
		elif growth != null:
			_draw_growth(at, radius, growth, on)
		elif on:
			OrnateFrame.stone(_road, at, 5.0, VIOLET)
		_road.draw_string(GameTheme.strong_font(), Vector2(at.x - 30.0, line + 46.0), str(level), HORIZONTAL_ALIGNMENT_CENTER, 60.0, 16, PALE if on else Color("#7b7299"))
		if ability != null:
			var name_at := clampf(at.x - 60.0, 0.0, wide - 120.0)
			_road.draw_string(GameTheme.strong_font(), Vector2(name_at, line + 63.0), ability.title, HORIZONTAL_ALIGNMENT_LEFT if name_at <= 0.0 else HORIZONTAL_ALIGNMENT_RIGHT, 120.0, 14, VIOLET.lightened(0.2) if on else Color("#7b7299"))

## A step where an ability grows: its sign, with rings that spread from it.
func _draw_growth(at: Vector2, radius: float, ability: MagicAbility, on: bool) -> void:
	var tint := Color.WHITE if on else Color(0.42, 0.40, 0.55)
	_road.draw_texture_rect(ability.emblem, Rect2(at - Vector2.ONE * (radius - 2.0), Vector2.ONE * (radius - 2.0) * 2.0), false, tint)
	for i in 2:
		var part := fposmod(_clock * 0.45 + i * 0.5, 1.0)
		_road.draw_arc(at, radius + 2.0 + 9.0 * part, 0.0, TAU, 36, Color(ability.tint, (0.55 if on else 0.18) * (1.0 - part)), 1.6, true)
	_road.draw_string(GameTheme.strong_font(), Vector2(at.x - 60.0, 113.0), ability.area_title, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 14, VIOLET.lightened(0.2) if on else Color("#7b7299"))

func _card(parent: Control, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", GameTheme.card(NIGHT, Color(VIOLET, 0.30), 8, 14, 10))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	panel.add_child(column)
	return column
