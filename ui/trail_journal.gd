class_name TrailJournal
extends VBoxContainer

const BASE := Color("#121d31")
const OUTLINE := Color("#2c3f5f")
const TRACKS := [
	["ground_dash","air_dash","levitation"], ["double_jump","wall_jump","wall_run"],
	["recovery","efficiency"]
]
const ATTRIBUTES := [
	["speed", "Run and sprint speed"],
	["jump_power", "Jump height and wall kicks"],
	["agility", "Acceleration and traversal"],
	["endurance", "Stamina and recovery"]
]
const TRIAL_STYLES := {
	"speed": Color("#98e2ca"),"precision": Color("#f0c27b"),"freestyle": Color("#efa485")
}

var _progress: ParkourProgress
var _definitions: Array[ChallengeRoute] = []
var _section: VBoxContainer
var _detail_title: Label
var _detail_text: Label
var _detail_tip: Label
var _training_tab: Button
var _trials_tab: Button
var _mark_tab: Button
var _echoes_tab: Button
## For whoever Tharser sends out.
var _missions_tab: Button
## Only for whoever has met the wizard and woke up their magic.
var _mastery_tab: Button
var _story_tab: Button
var _hud: GameHUD

func setup(progress: ParkourProgress, routes: Array[ChallengeRoute], hud: GameHUD = null) -> void:
	_progress = progress
	_hud = hud
	_definitions = routes
	custom_minimum_size.x = 900
	add_theme_constant_override("separation",12)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation",8)
	add_child(tabs)
	if _hud != null and _hud.story.guide != null:
		_story_tab = _tab("Story",tabs,show_story)
	_training_tab = _tab("Training",tabs,_training)
	_trials_tab = _tab("Trials",tabs,_trials)
	_mark_tab = _tab("The mark",tabs,_mark)
	_echoes_tab = _tab("Echoes",tabs,_echoes)
	if progress.tutorial_done() and progress.can_fight() or progress.missions_done > 0 or progress.developer_unlock:
		_missions_tab = _tab("Missions",tabs,_missions)
	if _hud != null and (progress.magic.met or progress.magic.practice):
		_mastery_tab = _tab("Mastery",tabs,show_mastery)
		_mastery_tab.add_theme_color_override("font_color",MasteryPage.VIOLET.lightened(0.35))
	_section = VBoxContainer.new()
	add_child(_section)
	_training()

func show_story() -> void:
	if _story_tab == null:
		return
	_select(_story_tab)
	var page := StoryPage.new()
	_section.add_child(page)
	page.setup(_hud.story.guide,_hud)

func show_mastery() -> void:
	if _mastery_tab == null:
		return
	_select(_mastery_tab)
	var page := MasteryPage.new()
	_section.add_child(page)
	page.setup(_progress,_hud)

func _training() -> void:
	_select(_training_tab)
	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation",13)
	_section.add_child(grid)
	var stats := _column_card(grid, 314)
	var tree := _column_card(grid, 541)
	_add_stat(stats,"mastery","Unlocks movement abilities",GameTheme.HONEY)
	for attribute: Array in ATTRIBUTES:
		_add_stat(stats,attribute[0],attribute[1],GameTheme.MINT)
	stats.add_child(_label("Best combo   %d" % _progress.best_combo,16,GameTheme.HONEY,true))

	tree.add_child(_label("ABILITY PATHS",15,GameTheme.MUTED,true))
	for track: Array in TRACKS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation",7)
		tree.add_child(row)
		for index in track.size():
			if index > 0:
				row.add_child(_label("›",24,GameTheme.MINT,true))
			_skill(row,track[index])
	var detail := _column_card(tree,0,GameTheme.INSET)
	_detail_title = _label("",19,GameTheme.HONEY,true)
	_detail_text = _label("",17,GameTheme.IVORY)
	_detail_tip = _label("",16,GameTheme.MINT)
	for line in [_detail_title,_detail_text,_detail_tip]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(line)
	_detail_tip.custom_minimum_size.y = 41
	var picked := "ground_dash"
	for id: String in _progress.skill_ids():
		if not _progress.skill_info(id).unlocked:
			picked = id
			break
	_show_skill(picked)

func _add_stat(parent: VBoxContainer, id: String, description: String, tint: Color) -> void:
	var stat := _progress.attribute(id)
	var group := VBoxContainer.new()
	group.add_theme_constant_override("separation",3)
	parent.add_child(group)
	var line := HBoxContainer.new()
	group.add_child(line)
	var title := _label(stat.name,18,tint,true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	line.add_child(_label("Lv %d" % stat.level,16,tint,true))
	var detail := HBoxContainer.new()
	group.add_child(detail)
	var improvement := (float(stat.level) - 1.0) * float(stat.modifier) * 100.0
	var caption := description if is_zero_approx(improvement) else "%s  +%.1f%%" % [description,improvement]
	var text := _label(caption,13,GameTheme.MUTED)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_child(text)
	var xp := "%d / %d XP" % [stat.xp,stat.needed] if stat.needed > 0 else "MAX"
	detail.add_child(_label(xp,13,GameTheme.IVORY))
	var bar := RunTelemetry.meter(tint)
	bar.value = float(stat.xp)/float(stat.needed) if stat.needed > 0 else 1.0
	group.add_child(bar)

func _skill(parent: HBoxContainer, id: String) -> void:
	var skill := _progress.skill_info(id)
	var button := RuneButton.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(129,53)
	button.add_theme_font_override("font",GameTheme.strong_font())
	button.add_theme_font_size_override("font_size",16)
	var state := "UNLOCKED" if skill.unlocked else _asked(skill).to_upper()
	if _progress.developer_unlock and not skill.unlocked:
		state = "PRACTICE"
	button.text = "%s\n%s" % [skill.name,state]
	if skill.unlocked:
		button.add_theme_stylebox_override("normal",GameTheme.card(Color("#2f4a5e"),Color("#86c9bd"),7,6,6))
	if not skill.unlocked and not _progress.developer_unlock:
		button.add_theme_stylebox_override("normal",GameTheme.card(Color("#15223a"),Color("#33486a"),7,6,6))
	button.pressed.connect(_show_skill.bind(id))
	parent.add_child(button)

func _asked(skill: Dictionary) -> String:
	return "Phase " + AstralPath.numeral(skill.phase) if skill.has("phase") else "Mastery %d" % skill.mastery

func _show_skill(id: String) -> void:
	var skill := _progress.skill_info(id)
	var status := "Unlocked" if skill.unlocked else _asked(skill)
	if not skill.unlocked and not str(skill.requires).is_empty():
		status += " + " + str(_progress.skill_info(skill.requires).name)
	_detail_title.text = "%s   ·   %s" % [skill.name,status]
	_detail_text.text = skill.description
	_detail_tip.text = skill.tutorial

func _trials() -> void:
	_select(_trials_tab)
	for route in _definitions:
		var card := _column_card(_section,900)
		var heading := HBoxContainer.new()
		card.add_child(heading)
		var title := _label(route.title,23,TRIAL_STYLES[route.id],true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heading.add_child(title)
		var replay := _progress.record(route.id)
		var record_text := "No record yet"
		if not replay.is_empty():
			var best := "%d points" % roundi(replay.value) if route.kind == ChallengeRoute.Kind.FREESTYLE else "%.2fs" % replay.value
			record_text = "%s   ·   %s" % [str(replay.rating).capitalize(),best]
		heading.add_child(_label(record_text,17,GameTheme.HONEY,true))
		card.add_child(_label(route.location,15,GameTheme.MUTED,true))
		card.add_child(_label(route.description,18,GameTheme.IVORY))
		var goal := "Gold %.1fs or faster" % route.gold_time
		if route.kind == ChallengeRoute.Kind.FREESTYLE:
			goal = "Bronze %d   /   Silver %d   /   Gold %d" % [
				route.score_targets.x,route.score_targets.y,route.score_targets.z]
		card.add_child(_label(goal,15,GameTheme.MINT))

func _mark() -> void:
	_select(_mark_tab)
	var phase := _progress.phase
	var info := AstralPath.info(phase)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",13)
	_section.add_child(row)

	var picture := _column_card(row,300,MarkEmblem.NIGHT,Color(MarkEmblem.LINE,0.30))
	picture.get_parent().size_flags_horizontal = Control.SIZE_FILL
	var emblem := MarkEmblem.make(214,phase)
	picture.add_child(emblem)
	emblem.pulse()
	var form := _label(str(info.form),22,MarkEmblem.PALE,true)
	form.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	picture.add_child(form)
	_gauge(picture,"Astral Essence","%d%%" % roundi(_progress.essence()*100.0),_progress.essence(),MarkEmblem.LINE)

	var words := _column_card(row,560)
	words.add_child(_label("PHASE %s OF VII" % AstralPath.numeral(phase),14,MarkEmblem.LINE,true))
	words.add_child(_label(info.name,30,GameTheme.IVORY,true))
	words.add_child(_paragraph(info.text,17,GameTheme.MUTED))
	var steps := AstralPath.steps(phase+1,_progress)
	if steps.is_empty():
		words.add_child(_label("NEXT",14,GameTheme.HONEY,true))
		words.add_child(_paragraph("The road goes on in a later chapter. Trail Suns and Mastery still make the mark stronger.",17,GameTheme.IVORY))
	else:
		var next := AstralPath.info(phase+1)
		words.add_child(_label("NEXT   ·   %s" % next.name,17,GameTheme.HONEY,true))
		for step: Array in steps:
			var have := mini(step[1],step[2])
			_gauge(words,step[0],"%d / %d" % [have,step[2]],float(have)/step[2],GameTheme.MINT)
		var gifts := PackedStringArray()
		for id: String in next.get("gifts",[]):
			gifts.append(_progress.skill_info(id).name)
		if not gifts.is_empty():
			words.add_child(_paragraph("Opens %s right away." % ", ".join(gifts),16,GameTheme.MINT))

	var forms := HBoxContainer.new()
	forms.add_theme_constant_override("separation",10)
	_column_card(_section,900,MarkEmblem.NIGHT,Color(MarkEmblem.LINE,0.30)).add_child(forms)
	for id: String in AstralPath.FORMS:
		var reached: bool = phase >= AstralPath.FORMS[id]
		var cell := HBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_theme_constant_override("separation",6)
		forms.add_child(cell)
		var small := MarkEmblem.make(62,AstralPath.FORMS[id],2.4)
		small.dim(1.0 if reached else 0.22)
		cell.add_child(small)
		var title := _label(id if reached else "?",17,MarkEmblem.PALE if reached else Color(MarkEmblem.PALE,0.45),true)
		title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		cell.add_child(title)

func _echoes() -> void:
	_select(_echoes_tab)
	_section.add_child(_paragraph("What you found out about the time before the islands. %d of %d." % [_progress.story.size(),Echoes.LIST.size()],17,GameTheme.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",13)
	_section.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",6)
	row.add_child(grid)
	var card := _column_card(row,330,MarkEmblem.NIGHT,Color(MarkEmblem.LINE,0.30))
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := _paragraph("Nothing yet",24,MarkEmblem.PALE)
	title.add_theme_font_override("font",GameTheme.strong_font())
	card.add_child(title)
	var words := _paragraph("Listen to the people of Willow Run, and look at the old stones.",18,GameTheme.IVORY)
	card.add_child(words)
	for id: String in Echoes.LIST:
		var known := _progress.story.has(id)
		var button := RuneButton.new()
		button.text = Echoes.LIST[id][0] if known else "Not found yet"
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(271,38)
		button.add_theme_font_override("font",GameTheme.strong_font())
		button.add_theme_font_size_override("font_size",16)
		button.add_theme_color_override("font_color",MarkEmblem.PALE)
		button.disabled = not known
		grid.add_child(button)
		var read := func() -> void:
			title.text = Echoes.LIST[id][0]
			words.text = Echoes.LIST[id][1]
		button.pressed.connect(read)
		if known and id == _progress.story.keys().back():
			read.call()

## What is out there grows with the missions, so the list names what comes next.
const MISSION_NEWS := [
	[1, "Stepping stones, beams and hurdles"], [2, "Climbs, and the first dark crystals"], [3, "Stones that swing"],
	[4, "Stones that crumble under your feet"], [5, "A Herald, and again every fifth mission"], [6, "Longer ways: two obstacles in a row"],
	[16, "Three obstacles in a row"], [30, "Four in a row"], [50, "Five in a row, and it never ends"]
]
const MISSION_KINDS := [
	["Crossing", "Find the way to the anchor on the last piece of land and light it."],
	["Cleansing", "Break every dark crystal first. They do not all grow on the ground."],
	["Herald", "It drinks from the anchor. Let it charge, step aside, and hit it while it is out of breath."]
]

func _missions() -> void:
	_select(_missions_tab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",13)
	_section.add_child(row)
	var next := _progress.mission_level
	var left := _column_card(row,330,MarkEmblem.NIGHT,Color(MarkEmblem.LINE,0.30))
	left.get_parent().size_flags_horizontal = Control.SIZE_FILL
	left.add_child(_label("NEXT",14,MarkEmblem.LINE,true))
	left.add_child(_label("Mission %d" % next,30,GameTheme.IVORY,true))
	left.add_child(_paragraph("Ask Tharser. Every mission is a piece of the world that broke, bigger and further out than the last. Light its anchor, and it comes home. You see it in the sky around Willow Run.",16,GameTheme.MUTED))
	_gauge(left,"Pieces brought home",str(_progress.missions_done),minf(1.0,_progress.missions_done/float(Chronicle.PIECES)),MarkEmblem.LINE)
	var stars := float(_progress.mission_stars)/maxf(1.0,_progress.missions_done*3.0)
	_gauge(left,"Stars",str(_progress.mission_stars),stars,GameTheme.HONEY)
	left.add_child(_paragraph("One star for the anchor, one for a fast run and one for a clean run, with hardly a fall or a hit.",16,GameTheme.MUTED))

	var right := _column_card(row,530)
	for kind: Array in MISSION_KINDS:
		right.add_child(_label(kind[0],19,GameTheme.HONEY,true))
		right.add_child(_paragraph(kind[1],16,GameTheme.IVORY))
	right.add_child(_label("OUT THERE",14,GameTheme.MINT,true))
	# What was met last and what is new after it.
	var at := 0
	for i in MISSION_NEWS.size():
		if MISSION_NEWS[i][0] <= next:
			at = i
	for i in range(maxi(0,at-1),mini(MISSION_NEWS.size(),at+3)):
		var known: bool = MISSION_NEWS[i][0] <= next
		right.add_child(_paragraph("From mission %d   ·   %s" % MISSION_NEWS[i],16,GameTheme.IVORY if known else Color(GameTheme.MUTED,0.70)))
	_section.add_child(_paragraph("Fall four times in the same place, and Tharser carries you across. Friends in your game can join with J. Everybody gets the same mission, made for whoever has the least training. X takes you back.",16,GameTheme.MUTED))

func _gauge(parent: Control, title: String, amount: String, fraction: float, tint: Color) -> void:
	var line := HBoxContainer.new()
	parent.add_child(line)
	var name_label := _label(title,16,GameTheme.IVORY)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(name_label)
	line.add_child(_label(amount,16,tint,true))
	var bar := RunTelemetry.meter(tint)
	bar.value = fraction
	parent.add_child(bar)

func _paragraph(value: String, points: int, tint: Color) -> Label:
	var label := _label(value,points,tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _select(button: Button) -> void:
	for child in _section.get_children():
		_section.remove_child(child)
		child.queue_free()
	for tab: Button in [_story_tab,_training_tab,_trials_tab,_mark_tab,_echoes_tab,_missions_tab,_mastery_tab]:
		if tab == null:
			continue
		tab.set_pressed_no_signal(button == tab)

func _tab(text: String,parent: Control,callback: Callable) -> Button:
	var button := RuneButton.new()
	button.text = text
	button.toggle_mode = true
	button.pressed.connect(callback)
	button.custom_minimum_size.x = 121.0
	parent.add_child(button)
	return button

func _column_card(parent: Control, width: float, color := BASE, edge := OUTLINE) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = width
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel",GameTheme.card(color,edge,8,13,9))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation",7)
	panel.add_child(column)
	return column

func _label(value: String, points: int, tint: Color, display := false) -> Label:
	return GameTheme.text(value, points, tint, display)
