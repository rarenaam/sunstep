class_name DeveloperPage
extends VBoxContainer
## The page of the Developer Tools: every scene and effect again, and a knob
## for everything else. What the knobs do is up to DeveloperMode.

const TABS := ["Scenes", "World", "Runner", "Story", "Fights", "Places"]
const TALL := 474.0
const INSIDE := {"Scenes": "The Beyond, the beginning and all the others again, every effect and every move, also in a loop",
	"World": "Time of day, light, slow motion, and a camera that flies by itself",
	"Runner": "Free flight, every ability, speed, magic and the mark",
	"Story": "Every chapter from any step, on a copy of your save",
	"Fights": "An attack on Wellspring, any mission, and any wave at The Center",
	"Places": "Every island, everybody in the village and the trials"}
const LANDS := {"": "Any land", "meadow": "Meadow", "autumn": "Autumn", "pines": "Pines", "blossom": "Blossom", "dusk": "Dusk"}
const GOALS := {-1: "Any goal", 0: "Only the way", 1: "Dark crystals", 2: "A Herald"}
const SHADOWS := {-1.0: "As it is", 0.0: "Clear sky", 0.5: "Half dark", 1.0: "Dark"}

## What was open last time, for as long as the game runs.
static var tab := "Scenes"
static var group := ""
static var chapter := 0
static var repeats := true
static var level := 5
static var land := ""
static var goal := -1
static var wave := 10

var _hud: GameHUD
var _tools: DeveloperMode
var _tabs := {}
var _section := VBoxContainer.new()

func setup(hud: GameHUD, tools: DeveloperMode) -> void:
	_hud = hud
	_tools = tools
	add_theme_constant_override("separation", 9)
	var practice := hud.add_toggle("Developer mode", tools.on, func(enabled: bool) -> void:
		hud.practice_changed.emit(enabled)
		hud.show_development.call_deferred(), self)
	practice.name = "DeveloperMode"
	_words("Your save stands still while this is on. When you turn it off, everything is back the way it was." if tools.on
		else "Every scene again whenever you like, every ability open, and a knob for everything else. Your save stands still meanwhile: nothing you do here is kept.", self)
	add_child(OrnateRule.new())
	var row := HBoxContainer.new()
	row.name = "Tabs"
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	for name: String in TABS:
		var button := RuneButton.new()
		button.name = name
		button.text = name
		button.toggle_mode = true
		button.disabled = not tools.on
		button.custom_minimum_size.y = 40.0
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_override("font", GameTheme.strong_font())
		button.pressed.connect(func() -> void:
			hud.play_ui()
			show_tab(name))
		row.add_child(button)
		_tabs[name] = button
	_section.name = "Section"
	_section.custom_minimum_size.y = TALL
	_section.add_theme_constant_override("separation", 10)
	add_child(_section)
	show_tab(tab)

func show_tab(name: String) -> void:
	tab = name
	for id: String in _tabs:
		(_tabs[id] as Button).set_pressed_no_signal(id == name and _tools.on)
	for child in _section.get_children():
		_section.remove_child(child)
		child.queue_free()
	if not _tools.on:
		for id: String in INSIDE:
			var line := _row(_section, 14)
			var what := _hud.make_text(id, 18, GameTheme.IVORY, true)
			what.custom_minimum_size.x = 120.0
			line.add_child(what)
			line.add_child(_hud.make_text(INSIDE[id], 17, GameTheme.MUTED))
		_explain_keys()
		return
	match name:
		"Scenes": _scenes()
		"World": _world()
		"Runner": _runner()
		"Story": _story()
		"Fights": _fights()
		"Places": _places()

func _again() -> void:
	show_tab(tab)

# --- Scenes ---

func _scenes() -> void:
	var scenes := _tools.scenes
	if group.is_empty():
		group = scenes.groups()[0]
	var row := _row(_section, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var names := _column(row, 214.0)
	for one in scenes.groups():
		var button := _button(one, names, func() -> void:
			group = one
			_again())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_mark(button, one == group)
	var side := _column(row)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var acts := scenes.of(group)
	var ids := acts.map(func(act: ScenePlayer.Act) -> String: return act.id)
	var top := _row(side, 14)
	var all := _button("All of them in a row", top, _play.bind(_in_order(ids)))
	all.name = "PlayAll"
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var loop := _hud.add_toggle("Repeat until I stop it", repeats, func(on: bool) -> void: repeats = on, top)
	loop.name = "Repeat"
	loop.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var grid := _grid(side, 3 if acts.size() > 8 else 2)
	grid.name = "Acts"
	for act in acts:
		var button := _button(act.title, grid, _play.bind([act.id]))
		button.name = act.id
		button.disabled = _tools.together.call() and act.id.begins_with("well_")
		if acts.size() <= 8:
			button.custom_minimum_size.y = 52.0
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_child(space)
	_keys(side, [["E", "Next"], ["R", "Again"], ["L", "Repeat"], ["K", "Freeze"], ["V", "Fly around"], ["H", "Only the picture"], ["ESC", "Stop"]])

## In the order in which it happens, not with the finest one first.
func _in_order(ids: Array) -> Array:
	if group == SceneActs.BEYOND:
		return ["beyond_rift", "beyond_crossing", "beyond_ritual"]
	return ids

func _play(ids: Array) -> void:
	_tools.going_on.emit()
	_tools.scenes.play(ids, repeats)

# --- World ---

func _world() -> void:
	var alone: bool = not _tools.together.call()
	var mood := _tools.valley.mood
	var row := _row(_section, 44)
	var left := _column(row)
	var right := _column(row)
	for side: Control in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title("Light", left)
	var hour := _hud.add_slider("Time of day", 0.0, 23.75, mood.hour, func(value: float) -> void: mood.hour = value, "%05.2f", left)
	hour.name = "Hour"
	(hour.get_child(1) as HSlider).step = 0.25
	_clock_words(hour, mood.hour)
	(hour.get_child(1) as HSlider).value_changed.connect(func(value: float) -> void: _clock_words(hour, value))
	(hour.get_child(1) as HSlider).editable = alone
	var clock := _hud.add_toggle("The clock stands still", mood.stopped, func(on: bool) -> void: mood.stopped = on, left)
	clock.name = "StopClock"
	clock.disabled = not alone
	_pick("Light", {SkyMood.Light.CYCLE: "Day and night", SkyMood.Light.EVENING: "Evening", SkyMood.Light.DAY: "Bright day"}, mood.light,
		func(value: Variant) -> void: mood.choose(value), left).name = "Light"
	_pick("Shadow of the Null", SHADOWS, _tools.gloom, func(value: Variant) -> void: _tools.gloom = value, left).name = "Shadow"
	_title("Speed", right)
	var pace := _hud.add_slider("Speed of the game", 0.05, 3.0, _tools.speed, func(value: float) -> void: _tools.speed = value, "", right)
	pace.name = "Speed"
	(pace.get_child(1) as HSlider).editable = alone
	var normal := _button("Back to normal speed", right, func() -> void:
		_tools.speed = 1.0
		_again())
	normal.disabled = not alone
	_title("Picture", right)
	_hud.add_toggle("Only the picture, without meters and words", _hud.bare, func(on: bool) -> void: _hud.bare = on, right).name = "Bare"
	_hud.add_toggle("Without the runner", _tools._camera.alone, func(on: bool) -> void: _tools._camera.alone = on, right).name = "Alone"
	_button("Fly around with a free camera", right, func() -> void:
		_tools.going_on.emit()
		_tools._camera.let_loose(true)
		_tools.changed.emit(true)).name = "FreeCamera"
	if not alone:
		_words("The clock and the speed belong to everybody, so they wait until you play alone again.", _section)
	_explain_keys()

func _clock_words(slider: Control, hour: float) -> void:
	(slider.get_child(0).get_child(1) as Label).text = "%02d:%02d" % [int(hour), roundi(fmod(hour, 1.0) * 60.0)]

# --- Runner ---

func _runner() -> void:
	var progress := _hud.progress
	var runner := _hud.readout.runner
	var row := _row(_section, 44)
	var left := _column(row)
	var right := _column(row)
	for side: Control in [left, right]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title("What you can do", left)
	_hud.add_toggle("Free flight   ·   F", runner.flying, _tools.fly, left).name = "FreeFlight"
	var tuning := runner.tuning
	_hud.add_slider("Flight speed", 4.0, 60.0, tuning.fly_speed, func(value: float) -> void: tuning.fly_speed = value, "%.0f m/s", left).name = "FlightSpeed"
	_hud.add_toggle("Every ability is open", progress.open_skills, func(on: bool) -> void: progress.open_skills = on, left).name = "OpenSkills"
	_hud.add_toggle("Nothing hurts you", _tools.harmless, func(on: bool) -> void: _tools.harmless = on, left).name = "Harmless"
	_hud.add_toggle("Stamina and magic never run out", _tools.endless, func(on: bool) -> void: _tools.endless = on, left).name = "Endless"
	_title("How strong you are", right)
	for part: Array in [["speed", "Running", "RunSpeed"], ["jump_power", "Jumping", "JumpPower"], ["agility", "Turning and climbing", "Agility"]]:
		_hud.add_slider(part[1], 0.5, 3.0, float(progress.boosts.get(part[0], 1.0)),
			func(value: float) -> void: _tools.boost(part[0], value), "", right).name = part[2]
	_hud.add_slider("Magic Mastery", 1.0, float(progress.magic.top()), progress.magic.reach(), func(value: float) -> void: progress.lent_level = int(value), "%.0f", right).name = "MagicLevel"
	var phases := {}
	for number in range(1, AstralPath.PHASES.size() + 1):
		phases[number] = "%s   ·   %s" % [AstralPath.numeral(number), AstralPath.info(number).name]
	_pick("The mark", phases, progress.phase, func(value: Variant) -> void: _tools.set_phase(value), right).name = "Mark"

# --- Story ---

func _story() -> void:
	var guide := _tools.guide
	var line := guide.line
	var progress := _hud.progress
	if chapter == 0:
		chapter = clampi(line.current().number, 1, 6)
	var alone: bool = not _tools.together.call()
	_words(_where_the_story_is(), _section, GameTheme.HONEY)
	var row := _row(_section, 14)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var names := _column(row, 334.0)
	names.name = "Chapters"
	for one in line.chapters:
		if one.later:
			continue
		var button := _button("%s   %s" % [one.numeral(), one.title], names, func() -> void:
			chapter = one.number
			_again())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_mark(button, one.number == chapter)
	var side := _column(row)
	side.name = "Steps"
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for step in line.chapter(chapter).steps:
		var one := _row(side, 12)
		one.name = step.id
		var words := _hud.make_text(step.words, 17, GameTheme.HONEY if step == guide.step else (GameTheme.MINT if step.is_done() else GameTheme.IVORY))
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		one.add_child(words)
		var button := _button("Play from here", one, func() -> void: _tools.play_from(step.id), not alone)
		button.name = "Play"
		button.custom_minimum_size.x = 176.0
	var below := _grid(_section, 4)
	below.name = "StoryTools"
	_button("Play on with a copy of my story", below, _tools.play_own, not alone).name = "Own"
	var finish := _button("Finish the next step", below, func() -> void:
		_tools.finish_step()
		chapter = clampi(line.current().number, 1, 6)
		_again())
	finish.name = "Finish"
	finish.disabled = guide.step == null or not alone
	var there := _button("Go to the next step", below, _tools.go_to_goal)
	there.name = "Goal"
	there.disabled = guide.step == null or not alone
	var stop := _button("Stop, back to my own story", below, func() -> void:
		_tools.stop_story()
		_again())
	stop.name = "Stop"
	stop.disabled = not progress.rehearsing
	if not alone:
		_words("Another story waits until you play alone again.", _section)

func _where_the_story_is() -> String:
	var guide := _tools.guide
	var next := "Next:  %s" % guide.step.words if guide.step != null else "Everything that has been written is done"
	var place := "Chapter %s   ·   %s" % [guide.chapter.numeral(), next]
	if _hud.progress.rehearsing:
		return "A story to try things out in, it is never saved.   " + place
	return "Your own story, standing still.   " + place

# --- Fights ---

func _fights() -> void:
	var alone: bool = not _tools.together.call()
	var row := _row(_section, 30)
	var left := _column(row)
	var right := _column(row)
	var third := _column(row)
	for side: Control in [left, right, third]:
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = 1.0
	_center(third, alone)
	_title("Wellspring", left)
	for part: Array in [["Start the attack", _tools.start_attack, "Attack"], ["The next wave, now", _tools.next_wave, "NextWave"],
		["Win", _tools.end_attack.bind(true), "Win"], ["Lose", _tools.end_attack.bind(false), "Lose"]]:
		_button(part[0], left, part[1], not alone).name = part[2]
	_title("One more of the Hollow", left)
	var kinds := _grid(left, 3)
	for part: Array in [["Leech", HollowCreature.Kind.LEECH], ["Gazer", HollowCreature.Kind.GAZER], ["Herald", HollowCreature.Kind.HERALD]]:
		_button(part[0], kinds, _tools.call_one.bind(part[1]), not alone).name = part[0]
	_title("A mission", right)
	var strength := _hud.add_slider("Level", 1.0, 60.0, level, func(value: float) -> void: level = int(value), "%.0f", right)
	strength.name = "Level"
	_pick("Land", LANDS, land, func(value: Variant) -> void: land = value, right).name = "Land"
	_pick("The anchor", GOALS, goal, func(value: Variant) -> void: goal = value, right).name = "Goal"
	_words("Every fifth level has a Herald. Crystals come from level 2 on.", right)
	_button("Go to this mission", right, func() -> void: _tools.start_mission(level, land, goal), not alone).name = "Mission"
	var inside := _tools.missions.inside and _tools.missions.stage == MissionRun.Stage.OPEN and alone
	var more := _grid(right, 3)
	for part: Array in [["Break it", _tools.clear_mission, "Clear"], ["Go there", _tools.go_to_anchor, "Anchor"], ["Light it", _tools.light_anchor, "LightAnchor"]]:
		_button(part[0], more, part[1], not inside).name = part[2]
	if not alone:
		_words("Fights belong to everybody who plays along, so these wait until you play alone again.", _section)

## The war for the crystal.
func _center(side: Control, alone: bool) -> void:
	_title("The Center", side)
	_hud.add_slider("Wave", 1.0, 60.0, wave, func(value: float) -> void: wave = int(value), "%.0f", side).name = "Wave"
	_button("Fight from this wave on", side, func() -> void: _tools.start_war(wave), not alone).name = "War"
	var going := _tools.war.taking_part() and alone
	var more := _grid(side, 2)
	for part: Array in [["Clear this wave", _tools.finish_war_wave, "ClearWave"], ["Ten boosts", _tools.give_boosts.bind(10), "Boosts"]]:
		_button(part[0], more, part[1], not going).name = part[2]
	_button("End this run", side, _tools.end_war, not going).name = "EndWar"
	_title("One more of the Ashborn", side)
	var kinds := _grid(side, 3)
	for part: Array in [["Brute", HollowCreature.Kind.BRUTE], ["Slinger", HollowCreature.Kind.SLINGER], ["Warlord", HollowCreature.Kind.WARLORD]]:
		_button(part[0], kinds, _tools.call_fighter.bind(part[1]), not alone).name = part[0]
	_words("In developer mode every weapon on the rack is open.", side)

# --- Places ---

func _places() -> void:
	_title("Islands", _section)
	var grid := _grid(_section, 4)
	grid.name = "Teleports"
	for id: String in IslandAtlas.ISLANDS:
		for number in IslandAtlas.count(id):
			var title := IslandAtlas.title(id) + (" %d" % (number + 1) if IslandAtlas.count(id) > 1 else "")
			_button(title, grid, _go.bind(func() -> void: _tools.go(IslandAtlas.spot(id, number))))
	_title("Right next to", _section)
	var close := _grid(_section, 4)
	close.name = "Close"
	var valley := _tools.valley
	for person: TrailNPC in valley.residents + valley.life.folk:
		_button(person.profile.speaker, close, _go.bind(func() -> void: _tools.go_near(IslandAtlas.HOME, person.global_position + Vector3.UP)))
	_button("The violet rift", close, _go.bind(func() -> void: _tools.go_near(IslandAtlas.HOME, ExpansionLayout.ground(BeyondLayout.DOOR, 1.0))))
	_button("The wizard", close, _go.bind(func() -> void: _tools.go_near(BeyondLayout.ID, valley.beyond.wizard.global_position + Vector3.UP)))
	_button("Your own room", close, _go.bind(func() -> void: _tools.go(IslandAtlas.spot(HomeLayout.ID))))
	_title("Trials", _section)
	var trials := _grid(_section, 4)
	trials.name = "Trials"
	for route in _hud.trials.routes:
		_button(route.title, trials, func() -> void:
			_tools.go(IslandAtlas.nearest(ValleyGround.isle_at(Vector2(route.start.x, route.start.z)).id, route.start))
			_hud.trials.start(route))

func _go(there: Callable) -> void:
	there.call()
	_tools.going_on.emit()

# --- Parts ---

func _explain_keys() -> void:
	_title("Keys, while Developer mode is on", _section)
	var keys := GridContainer.new()
	keys.columns = 3
	keys.add_theme_constant_override("h_separation", 34)
	keys.add_theme_constant_override("v_separation", 7)
	_section.add_child(keys)
	for pair: Array in [["O", "Open these tools"], ["L", "The last scene again"], ["F", "Free flight.   SPACE up, CTRL down"],
		["V", "Free camera, WASD to fly"], ["K", "Freeze the world, or let it go on"], ["H", "Only the picture"]]:
		keys.add_child(_hud.add_key_line(pair[0], pair[1]))

func _row(parent: Control, gap: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", gap)
	parent.add_child(row)
	return row

func _column(parent: Control, wide := 0.0) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	column.custom_minimum_size.x = wide
	parent.add_child(column)
	return column

func _grid(parent: Control, columns: int) -> GridContainer:
	var grid := GridContainer.new()
	grid.columns = columns
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 7)
	parent.add_child(grid)
	return grid

func _title(words: String, parent: Control) -> void:
	parent.add_child(_hud.make_text(words, 16, GameTheme.HONEY, true))

func _words(words: String, parent: Control, tone := GameTheme.MUTED) -> void:
	var note := _hud.make_text(words, 16, tone)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(note)

func _keys(parent: Control, keys: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	for pair: Array in keys:
		row.add_child(_hud.add_key_line(pair[0], pair[1]))

func _button(label: String, parent: Control, callback: Callable, off := false) -> Button:
	var button := _hud.add_button(label, parent, callback)
	button.custom_minimum_size.y = 38.0
	button.add_theme_font_size_override("font_size", 17)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.clip_text = true
	button.disabled = off
	return button

func _mark(button: Button, chosen: bool) -> void:
	if chosen:
		button.add_theme_color_override("font_color", GameTheme.HONEY)
		button.add_theme_stylebox_override("normal", GameTheme.card(Color("#243a5c"), Color(GameTheme.HONEY, 0.65), 7, 18, 8))

## A few values to choose from. A press moves on to the next one.
func _pick(label: String, names: Dictionary, now: Variant, callback: Callable, parent: Control) -> HBoxContainer:
	var line := _row(parent, 9)
	var title := _hud.make_text(label, 18, GameTheme.IVORY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	title.clip_text = true
	var values := names.keys()
	var state := {"at": maxi(0, values.find(now))}
	var button := _hud.add_button(names[values[state.at]], line, func() -> void: pass)
	button.name = "Next"
	button.custom_minimum_size = Vector2(172.0 if tab == "Fights" else 234.0, 38.0)
	button.add_theme_font_size_override("font_size", 17)
	button.pressed.connect(func() -> void:
		state.at = (state.at + 1) % values.size()
		button.text = names[values[state.at]]
		callback.call(values[state.at]))
	return line
