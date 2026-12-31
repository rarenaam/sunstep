class_name CenterDesk
extends Node
## Everything about The Center that has to be said or chosen: what Tharser
## tells about it, the way there, three gifts after every wave, the weapons on
## the rack and how a run ended. The fighting itself is in CenterWar.

## A page is about to open, so the world has to wait.
signal opened

const WAVE_SOUND := preload("res://assets/audio/center_wave.wav")
const CLEAR_SOUND := preload("res://assets/audio/center_clear.wav")
const BOOST_SOUND := preload("res://assets/audio/center_boost.wav")
const DOWN_SOUND := preload("res://assets/audio/center_down.wav")
const FIRST := "longsword"
## Abilities that somebody has this close to the crystal, learned or not.
const LENT: Array[String] = ["ground_dash", "double_jump"]
const Stage := CenterWar.Stage

var war: CenterWar
var blade: BladeFighter
var music := CenterMusic.new()
## Whether something else is going on that no page should interrupt.
var busy := func() -> bool: return false
## Starts the story from its beginning.
var story_waits := func() -> bool: return false

var _runner: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _hud: GameHUD
var _journey: TutorialJourney
var _result: CenterWar.Result
var _opened: Array[String] = []
var _wait := 0.0

func setup(center: CenterWar, fighter: BladeFighter, runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, hud: GameHUD, journey: TutorialJourney) -> void:
	war = center
	blade = fighter
	_runner = runner
	_camera = camera
	_progress = progress
	_hud = hud
	_journey = journey
	journey.center = self
	music.war = war
	music.here = war.here
	add_child(music)
	war.stage_changed.connect(_on_stage)
	war.wave_cleared.connect(_on_cleared)
	war.offered.connect(func(_boosts: Array[String]) -> void: _wait = 1.1)
	war.went_down.connect(_on_down)
	war.back_up.connect(func() -> void: _hud.notify("Back on your feet   ·   They need you", GameTheme.MINT, 4))
	war.health_changed.connect(_follow_boosts)
	war.ended.connect(_on_end)
	journey.entered.connect(_on_island)
	blade.weapon_changed.connect(func(_id: String) -> void: war.place.show_open(best()))

# --- The way there ---

## He only offers it to somebody who knows how to move. From the title screen
## anybody can go.
func is_open() -> bool:
	return _progress.frozen or _progress.tutorial_done() or _progress.war_runs > 0

func ask() -> void:
	if _progress.hints.has("center_told"):
		_say("Straight into it, then. I will hold the rift for as long as you are there.\n\nThey have not stopped. They never do.",
			[["Open the rift", go], ["Tell me about it again", _tell], ["Not now", _hud.close_dialogue]])
		return
	_tell()

func _tell() -> void:
	_progress.know("center_told")
	_say("Far out, where all the rifts come together, there is a crystal. It is older than you, older than me. It held the energy of every world in one place, and as long as it did, worlds stayed whole.\n\nThen it became unstable. You have seen what that looks like. You run on it every day.",
		[["Why did it become unstable?", _tell_why], ["Who is out there?", _tell_war], ["Open the rift", go], ["Not now", _hud.close_dialogue]])

func _tell_why() -> void:
	_say("I do not know. I have heard five answers, and every one of them came from somebody who wants to have it.\n\nWhen I know, you will know.",
		[["Who is out there?", _tell_war], ["Open the rift", go], ["Not now", _hud.close_dialogue]])

func _tell_war() -> void:
	_say("Everybody. They say that whoever takes it holds the power of the universe, so nobody lets anybody else come close. The Hollow want to drink it. The Ashborn want to carry it home. They fight each other as hard as they will fight you.\n\nIt was a war before you got here. One good day will not end it. But every wave that you stop does not reach a world like this one.",
		[["Open the rift", go], ["Why did it become unstable?", _tell_why], ["Not now", _hud.close_dialogue]])

func go() -> void:
	_hud.close_dialogue()
	_journey.travel(CenterLayout.ID)

## From the title screen, without a rift.
func start_here() -> void:
	var spot := CenterLayout.spot()
	_journey.settle_at(spot)
	_journey.tracker.set_island(CenterLayout.ID)
	_runner.place_at(spot.arrival_point(), atan2(-spot.facing().x, -spot.facing().z))
	_camera.face(spot.facing())
	_camera.settle(_runner.global_position)

## What Tharser says beside his rift, out there.
func talk() -> void:
	if war.fighting():
		_say("I am holding it open! Say the word and I pull you out. Nobody will think less of you.",
			[["Not yet", _hud.close_dialogue], ["Take me home", _go_home]])
	elif story_waits.call():
		_say("You came straight here? No past, no lessons, just a weapon in your hands. I have met soldiers like that. I still remember most of their names.\n\nWhen you want to know how you got here, say so. It begins in your own room.",
			[["Show me how it began", _begin_story], ["What is that crystal?", _tell_there], ["Take me to Willow Run", _go_home], ["Back to it", _hud.close_dialogue]])
	else:
		_say(_greeting(), [["What is that crystal?", _tell_there], ["Who are the Ashborn?", _tell_ash], ["Take me home", _go_home], ["Stay here", _hud.close_dialogue]])

func _greeting() -> String:
	if best() == 0:
		return "A splinter of the crystal hangs low, right in the middle. Put your hand on it. Your mark does the rest, and they will come for the light of it.\n\nTake a weapon first. This close to it your mark burns brighter, so your feet will do things that you may not have learned yet."
	if best() < 10:
		return "Wave %d. Not bad at all. There is a weapon on that rack that has been looking at you.\n\nThey come back stronger every time. So do you." % best()
	return "Wave %d. They talk about you on the other side of those rifts now. I mean that as a warning." % best()

func _tell_there() -> void:
	_say("That is what held it all together. Look at the pieces that drift around it. Every one of them was somebody's home.\n\nDo not think that you can just take it because nobody is standing in front of it for a moment. Better fighters than us have thought that.",
		[["Who are the Ashborn?", _tell_ash], ["I will be careful", _hud.close_dialogue]])

func _tell_ash() -> void:
	_say("Stone with a fire inside. Their world went out, and they think that the crystal can light it again. I cannot even say that they are wrong to try.\n\nThey do not talk to us. Not yet.",
		[["What is that crystal?", _tell_there], ["I see", _hud.close_dialogue]])

func _go_home() -> void:
	_hud.close_dialogue()
	_journey.travel(IslandAtlas.HOME)

func _begin_story() -> void:
	_hud.close_dialogue()
	_hud.opening_wanted.emit()

func _say(text: String, choices: Array) -> void:
	if _hud.page == "dialogue":
		_hud.play_voice(GameHUD.REPLY)
	_hud.show_dialogue(_journey.guide.target, text, choices)

func _on_island(place: String) -> void:
	var there := place == CenterLayout.ID
	_runner.lent = LENT.duplicate() if there else ([] as Array[String])
	if there:
		war.knows_magic = _progress.magic.awakened
		war.best = _progress.best_wave()
		if blade.weapon.is_empty():
			take(_progress.weapon if Armory.has(_progress.weapon) else FIRST)
		war.place.show_open(best())
		blade.draw(true)
	_follow_boosts()

func best() -> int:
	return 999 if _progress.frozen else _progress.best_wave()

# --- During a run ---

func _on_stage(stage: Stage) -> void:
	if not war.here():
		if stage == Stage.COMING and war.wave == 1 and is_open():
			_hud.notify("Your friends went into The Center   ·   Ask Tharser", MarkEmblem.LINE, 4)
		return
	if stage == Stage.COMING:
		_hud.play_sound(WAVE_SOUND)
		if not blade.drawn and blade.magic != null and not blade.magic.active:
			blade.draw(true)
		if _hud.page == "boost":
			_hud.resume_pressed.emit()

func _on_cleared(wave: int) -> void:
	_hud.play_sound(CLEAR_SOUND)
	_progress.reward(mini(6 + wave * 2, 40))

func _follow_boosts() -> void:
	var there := war.here()
	_runner.fleet = 1.0 + (war.boosts.share("feet") if there else 0.0)
	if blade.magic != null:
		blade.magic.flow = 1.0 + (war.boosts.share("well") if there else 0.0)

func _on_down() -> void:
	_hud.play_sound(DOWN_SOUND)
	_hud.flash(Color("#ff5a3c", 0.32))
	if not war.friends_here() > 0:
		return
	_hud.notify("You are down   ·   Tharser pulled you out", CenterPanel.DANGER, 5)

func _on_end(result: CenterWar.Result) -> void:
	var before := _progress.best_wave()
	_progress.record_war(result.cleared, result.kills)
	_opened = Armory.opened_between(before, _progress.best_wave())
	_follow_boosts()
	if war.here():
		war.place.show_open(best())
		_result = result
		_wait = 1.5
	else:
		_hud.notify("The Center   ·   %s" % ("%d waves" % result.cleared if result.cleared != 1 else "1 wave"), MarkEmblem.LINE, 4)

func _process(delta: float) -> void:
	_wait = maxf(0.0, _wait - delta)
	if war == null or _wait > 0.0 or not _hud.page.is_empty() or busy.call() or _journey.travelling:
		return
	if not war.here():
		_result = null
	elif _result != null:
		opened.emit()
		_show_result()
	elif not war.offer.is_empty():
		opened.emit()
		show_boosts()

func _input(event: InputEvent) -> void:
	if _hud == null or _hud.page != "boost" or not (event is InputEventKey and event.pressed and not event.is_echo()):
		return
	var number := (event as InputEventKey).physical_keycode - KEY_1
	if number >= 0 and number < war.offer.size():
		get_viewport().set_input_as_handled()
		_choose(number)

## What a touch does out there. Returns true when it was one of ours.
func open(target: InteractionTarget) -> bool:
	if target == war.place.crystal_target:
		if war.stage in [Stage.IDLE, Stage.OVER]:
			war.enter()
		return true
	if target == war.place.rack_target:
		opened.emit()
		_hud.play_page()
		show_weapons()
		return true
	return false

# --- The pages ---

func show_boosts() -> void:
	_hud.play_page()
	_hud.open_page("boost", "WAVE %d CLEARED" % war.cleared, "Something settles in you", true, 960.0)
	var body := _hud.page_body()
	var row := _hud.make_row(14)
	body.add_child(row)
	for i in war.offer.size():
		_boost_card(row, i)
	var note := _hud.make_text("Press 1, 2 or 3. It stays with you until this run is over.", 15, GameTheme.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(note)

func _boost_card(row: Control, number: int) -> void:
	var id := war.offer[number]
	var about := WarBoosts.about(id)
	var tone := Color(str(about.tone))
	var button := _hud.add_button("", row, _choose.bind(number))
	button.name = "Boost%d" % number
	button.custom_minimum_size = Vector2(286.0, 214.0)
	var lines := _hud.make_stack(9)
	button.add_child(lines)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.offset_left = 20
	lines.offset_right = -20
	lines.offset_top = 18
	lines.offset_bottom = -16
	var top := _hud.make_row(9)
	top.alignment = BoxContainer.ALIGNMENT_BEGIN
	lines.add_child(top)
	top.add_child(_hud.make_key(str(number + 1), GameTheme.KEY, GameTheme.IVORY))
	top.add_child(_hud.make_text({"e9b86a": "WEAPON", "b58cff": "MAGIC", "6fc3ff": "BODY", "7fd6a2": "HEALTH", "ff9a7a": "DANGER"}[about.tone], 13, tone, true))
	lines.add_child(_hud.make_text(about.title, 26, GameTheme.IVORY, true))
	var words := _hud.make_text(WarBoosts.words(id), 17, GameTheme.MUTED)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(words)
	if about.has("most"):
		var level := war.boosts.level(id)
		var pips := ""
		for i in int(about.most):
			pips += "●" if i < level else ("◉" if i == level else "○")
		lines.add_child(_hud.make_text(pips, 15, tone))
	if number == 0:
		button.grab_focus()

func _choose(number: int) -> void:
	war.choose(number)
	_follow_boosts()
	_hud.play_sound(BOOST_SOUND)
	_hud.resume_pressed.emit()

func show_weapons() -> void:
	_hud.open_page("weapons", "THE CENTER", "The weapons they left behind", true, 1010.0)
	var body := _hud.page_body()
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	body.add_child(grid)
	var note := _hud.make_text("", 17, GameTheme.MUTED)
	note.custom_minimum_size.y = 26.0
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for id: String in Armory.ids():
		_weapon_card(grid, id, note)
	body.add_child(note)
	_hud.add_button("Back", body, _hud.resume_pressed.emit)

func _weapon_card(grid: Control, id: String, note: Label) -> void:
	var about := Armory.about(id)
	var open := Armory.is_open(id, best())
	var button := _hud.add_button("", grid, func() -> void:
		if open:
			take(id)
			blade.draw(true)
			_hud.resume_pressed.emit())
	button.name = "Weapon_" + id
	button.custom_minimum_size = Vector2(228.0, 168.0)
	button.disabled = not open
	var lines := _hud.make_stack(1)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	button.add_child(lines)
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var picture := TextureRect.new()
	picture.texture = Armory.icon(id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.custom_minimum_size = Vector2(84, 84)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.modulate = Color.WHITE if open else Color(0.16, 0.15, 0.22, 0.95)
	lines.add_child(picture)
	for line: Array in [[about.title if open else "?", 20, GameTheme.IVORY if open else GameTheme.MUTED, true],
			[("In your hands" if id == blade.weapon else str(about.kind)) if open else "Clear wave %d" % about.opens, 14, GameTheme.HONEY if id == blade.weapon or not open else GameTheme.MUTED, false]]:
		var label := _hud.make_text(line[0], line[1], line[2], line[3])
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lines.add_child(label)
	var tell := func() -> void: note.text = about.words if open else "It opens up once you have cleared wave %d in one run." % about.opens
	button.focus_entered.connect(tell)
	button.mouse_entered.connect(tell)
	if id == blade.weapon:
		button.grab_focus()

func take(id: String) -> void:
	blade.take(id)
	_progress.choose_weapon(id)

func _show_result() -> void:
	var result := _result
	_result = null
	_hud.open_page("war_result", "THE CENTER", "You held until wave %d" % result.wave, true, 620.0)
	var body := _hud.page_body()
	var line := _hud.make_text("The war goes on without you. It always does.", 17, GameTheme.MUTED)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.add_child(line)
	var row := _hud.make_row(40)
	body.add_child(row)
	for part: Array in [[str(result.cleared), "WAVES CLEARED"], [str(result.kills), "DEFEATED"], [MissionPanel.clock(result.seconds), "FIGHTING"]]:
		var stack := _hud.make_stack(0)
		row.add_child(stack)
		for text: Array in [[part[0], 36, GameTheme.IVORY], [part[1], 13, GameTheme.MUTED]]:
			var label := _hud.make_text(text[0], text[1], text[2], true)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stack.add_child(label)
	if result.best and result.cleared > 0:
		var record := _hud.make_text("Your best run so far", 19, GameTheme.MINT, true)
		record.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(record)
	for id in _opened:
		var news := _hud.make_text("On the rack   ·   %s, %s" % [Armory.about(id).title, str(Armory.about(id).kind).to_lower()], 19, GameTheme.HONEY, true)
		news.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(news)
	_opened.clear()
	_hud.add_button("Once more", body, func() -> void:
		_hud.resume_pressed.emit()
		war.enter()).grab_focus()
	_hud.add_button("Choose a weapon", body, show_weapons)
	_hud.add_button("Look around", body, _hud.resume_pressed.emit)
	_hud.add_button("Ask Tharser for the rift home", body, func() -> void:
		_hud.resume_pressed.emit()
		_journey.travel(IslandAtlas.HOME))

## Halfway through a run.
func show_leave() -> void:
	_hud.open_page("leave_war", "WAVE %d" % war.wave, "Stop fighting?", _hud.page.is_empty(), 520.0)
	var note := _hud.make_text("Tharser pulls you out, and what the crystal gave you is gone. Your best wave stays.", 16, GameTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hud.page_body().add_child(note)
	_hud.add_button("Fight on", _hud.page_body(), _hud.resume_pressed.emit).grab_focus()
	_hud.add_button("Pull me out", _hud.page_body(), func() -> void:
		_hud.resume_pressed.emit()
		war.give_up())
