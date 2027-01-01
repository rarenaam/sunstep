class_name GameHUD
extends CanvasLayer

signal resume_pressed
signal quit_pressed
signal settings_changed
signal picture_changed
signal settings_closed
signal save_pressed
signal retry_pressed
signal practice_changed(enabled: bool)
signal reset_confirmed
signal mission_left
signal mission_restarted
signal opening_wanted
signal opening_left
signal memory_left
## The other way to play: straight into the war at The Center.
signal center_wanted

const DAY_MOVES := "Day and night"
## Where the slider for the time of day begins.
const DAWN := 5.0
const UI_SOUND := preload("res://assets/audio/ui.wav")
const PAGE_SOUND := preload("res://assets/audio/page.wav")
const TOKEN_SOUND := preload("res://assets/audio/sun_pickup.wav")
const REWARD_SOUND := preload("res://assets/audio/reward.wav")
const GREET := preload("res://assets/audio/voice_greet.wav")
const REPLY := preload("res://assets/audio/voice_reply.wav")
const PART := preload("res://assets/audio/voice_part.wav")
const WAKE_SOUND := preload("res://assets/audio/mark_wake.wav")
const LEVEL_SOUND := preload("res://assets/audio/magic_level.wav")
const UNLOCK_SOUND := preload("res://assets/audio/magic_unlock.wav")
const OMEN_SOUND := preload("res://assets/audio/hollow_call.wav")
## The keys at the bottom of the pause menu.
const KEYS := [["WASD", "Move"], ["MOUSE", "Look"], ["SPACE", "Jump"], ["SHIFT", "Sprint"], ["CTRL", "Slide"], ["C", "Crouch"],
	["ALT", "Walk"], ["Q", "Dash"], ["E", "Interact"]]
const SHADE := Color(0.020, 0.036, 0.070, 0.66)
## Conversations leave the island in view.
const TALK_SHADE := Color(0.020, 0.036, 0.070, 0.34)
const LOGO := preload("res://assets/sunskip.svg")

@onready var screen: Control = $Screen

var settings: SunskipPreferences
var progress: ParkourProgress
var trials: ChallengeSession
var developer_tools := false
## What the Developer Tools can do. SunskipGame sets it.
var developer: DeveloperMode
## Only the picture, without meters, words and bars. A page still shows up.
var bare := false:
	set(value):
		bare = value
		for part: CanvasItem in _fixtures + [_telemetry, _corner, _prompt, frames, readout]:
			part.visibility_layer = 0 if bare else 1
		_cinema.bare = bare
var online: OnlineMenu
var page := ""
var _stamina: StaminaMeter
var _rate: Label
var _prompt: PanelContainer
var _prompt_label: Label
var _corner: PanelContainer
var _overlay: ColorRect
var _modal_center: VBoxContainer
var _modal_panel: OrnateFrame
var _content: VBoxContainer
var _title: Label
var _kicker: Label
var _body: VBoxContainer
var _sound := AudioStreamPlayer.new()
var _reward_sound := AudioStreamPlayer.new()
var _telemetry := RunTelemetry.new()
var _active_target: InteractionTarget
var _crossing := false
var _anim: Tween
var _place: Label
var _lessons: PanelContainer
var _lesson_title: Label
var _lesson_tip: Label
var _veil := ColorRect.new()
var _veil_motion: Tween
var _voice := AudioStreamPlayer.new()
var rift_veil := RiftVeil.new()
var _banner := PhaseBanner.new()
var attack := DefensePanel.new()
var mission := MissionPanel.new()
var war_panel := CenterPanel.new()
var center: CenterDesk
var missions: MissionRun
var frames := FrameCounter.new()
var hint := HintCard.new()
var story := StoryCard.new()
var readout := DeveloperReadout.new()
## Answers typed questions. Without it there is no place to type.
var conversation: Conversation
var _question: LineEdit
var _arrival: Label
var _arrival_motion: Tween
var _patient := false
var _announced := ""
var arcane := ArcaneBanner.new()
var magic := MagicPanel.new()
var primer: MagicPrimer
var _cinema := CinemaBars.new()
## Tells the story below the picture.
var narrator := Narrator.new()
## The opening is going on and can be left out.
var opening := func() -> bool: return false
## The last evening is going on. Also this one can be left.
var remembering := func() -> bool: return false
var _staged := false
var _fixtures: Array[Control] = []
var _fixture_motion: Tween

func _ready() -> void:
	TrailNPC.nameless = false
	screen.theme = GameTheme.build()
	_sound.stream = UI_SOUND
	_sound.volume_db = -14.0
	_sound.bus = &"Effects"
	add_child(_sound)
	_reward_sound.volume_db = -12.0
	_reward_sound.bus = &"Effects"
	add_child(_reward_sound)
	_voice.volume_db = -11.0
	_voice.bus = &"Effects"
	add_child(_voice)
	_create_location()
	_create_stamina()
	_create_prompt()
	_create_controls()
	_create_lessons()
	_create_arrival()
	screen.add_child(frames)
	screen.add_child(_banner)
	_banner.setup(self)
	screen.add_child(rift_veil)
	screen.move_child(rift_veil, 0)
	screen.add_child(narrator)
	screen.add_child(_cinema)
	screen.add_child(arcane)
	arcane.setup(self)
	_create_overlay()
	_create_veil()
	screen.move_child(_veil, _cinema.get_index())

func connect_world(runner: SunskipRunner, training: ParkourProgress, challenge: ChallengeSession, suns: int) -> void:
	progress = training
	trials = challenge
	screen.add_child(_telemetry)
	screen.move_child(_telemetry, 0)
	_telemetry.setup(runner, progress, trials, settings, suns)
	progress.xp_gained.connect(_on_xp)
	progress.level_up.connect(_on_level)
	progress.ability_unlocked.connect(_on_unlock)
	progress.combo_finished.connect(_on_combo)
	_lessons.reparent(_telemetry, false)
	_arrival.reparent(_telemetry)
	_telemetry.add_child(hint)
	readout.setup(self, runner)
	screen.add_child(readout)
	screen.move_child(readout, 0)
	# The rift bends the world, not the words on the screen.
	screen.move_child(rift_veil, 0)
	progress.save_failed.connect(func(message: String) -> void: _telemetry.notify(message, GameTheme.HONEY, 3))

func set_stamina(fraction: float, exhausted: bool) -> void:
	_stamina.update_value(fraction, exhausted)
	_rate.text = "%d%%" % roundi(fraction * 100.0)
	_rate.modulate = GameTheme.EMBER if exhausted else GameTheme.HONEY

func set_target(target: InteractionTarget) -> void:
	_active_target = target
	_show_prompt()
	if target != null:
		_prompt_label.text = "Start " + target.title if target.has_meta(&"trial") else target.prompt

## Nothing can be used halfway through a rift.
func set_crossing(busy: bool) -> void:
	_crossing = busy
	_show_prompt()

func _show_prompt() -> void:
	_prompt.visible = is_instance_valid(_active_target) and page.is_empty() and not _crossing and not _staged

func show_pause() -> void:
	open_page("pause", "SUNSKIP", "Paused", page.is_empty(), 520.0)
	add_button("Resume", _body, resume_pressed.emit).grab_focus()
	if opening.call():
		add_button("Skip the opening", _body, opening_left.emit)
	if remembering.call():
		add_button("Wake up from this evening", _body, memory_left.emit)
	if missions != null and missions.inside:
		add_button("Leave the mission", _body, show_leave)
	if center != null and center.war.taking_part():
		add_button("Stop fighting", _body, center.show_leave)
	add_button("Field guide", _body, show_journal)
	if online != null:
		add_button("Play together", _body, online.show_together)
	add_button("Settings", _body, show_settings)
	var saved := add_button("Save progress", _body, save_pressed.emit)
	saved.name = "SaveProgress"
	add_button("Developer Tools", _body, show_development)
	add_button("Quit game", _body, quit_pressed.emit)
	_body.add_child(OrnateRule.new())
	var keys := GridContainer.new()
	keys.columns = 3
	keys.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	keys.add_theme_constant_override("h_separation", 26)
	keys.add_theme_constant_override("v_separation", 6)
	_body.add_child(keys)
	for pair: Array in KEYS:
		keys.add_child(add_key_line(pair[0], pair[1]))

func show_journal(trainer: InteractionTarget = null, advice := "", on_magic := false) -> void:
	var spoken_to := is_instance_valid(trainer)
	var title := trainer.speaker if spoken_to else "Field guide"
	open_page("training" if spoken_to else "journal",
		"PARKOUR TRAINER" if spoken_to else _place.text.to_upper(), title, page.is_empty(), 963.0)
	if spoken_to:
		_body.add_child(make_text(advice, 17, GameTheme.MUTED))
		if conversation != null:
			conversation.interrupted = show_journal.bind(trainer, advice)
			_offer_question(trainer)
	var journal := TrailJournal.new()
	_body.add_child(journal)
	journal.setup(progress, trials.routes, self)
	if on_magic:
		journal.show_mastery()
	elif not spoken_to:
		journal.show_story()
	add_button("Back to the trail", _body, resume_pressed.emit).grab_focus()

func show_trial_result(result: Dictionary) -> void:
	open_page("result", str(result.title).to_upper(), "Trial complete" if not str(result.rating).is_empty() else "Trial ended", true, 620.0)
	var details := make_stack(7)
	_body.add_child(details)
	if not str(result.rating).is_empty():
		var medal := str(result.rating).capitalize()
		var medal_tone := Color("#eea477") if result.rating == "bronze" else GameTheme.HONEY
		if result.rating == "silver":
			medal_tone = Color("#d0e7e1")
		details.add_child(make_text(medal, 34, medal_tone, true))
	var value := "%d-point combo" % roundi(result.value) if result.style else "%.2f seconds" % result.elapsed
	details.add_child(make_text(value, 28, GameTheme.IVORY, true))
	if result.record:
		details.add_child(make_text("New personal best", 19, GameTheme.MINT, true))
	if result.practice:
		details.add_child(make_text("Development practice", 17, GameTheme.MUTED))
	elif result.xp > 0:
		details.add_child(make_text("+%d Mastery XP" % result.xp, 19, GameTheme.HONEY, true))
	if str(result.rating).is_empty():
		var summary := "Reach %d points for Bronze." % result.target if result.style else "%d of %d checkpoints reached." % [result.checkpoints, result.total]
		details.add_child(make_text(summary, 17, GameTheme.MUTED))
	add_button("Run again", _body, retry_pressed.emit).grab_focus()
	add_button("Back to the trail", _body, resume_pressed.emit)

## The Developer Tools have a page of their own, see DeveloperPage.
func show_development() -> void:
	open_page("development", "SUNSKIP", "Developer Tools", page.is_empty(), 1190.0)
	var tools := DeveloperPage.new()
	tools.name = "DeveloperPage"
	_body.add_child(tools)
	tools.setup(self, developer)
	var last := make_row(10)
	_body.add_child(last)
	if developer_tools:
		add_button("Reset saved progress…", last, show_reset).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_button("Back", last, show_pause).size_flags_horizontal = Control.SIZE_EXPAND_FILL

func show_reset(failed := false) -> void:
	open_page("reset", "DEVELOPER TOOLS", "Reset progress?", false, 616.0)
	_body.add_child(make_text("A reset starts a fresh profile and keeps the previous save as a backup.", 17, GameTheme.MUTED))
	if failed:
		_body.add_child(make_text("Reset could not be saved. Your current progress is intact.", 17, GameTheme.HONEY))
	add_button("Keep progress", _body, show_development).grab_focus()
	add_button("Reset this profile", _body, reset_confirmed.emit)

func save_feedback(saved: bool) -> void:
	var button := _body.get_node_or_null("SaveProgress") as Button
	if button != null:
		button.text = "Progress saved" if saved else "Save failed"

## The mark takes a new shape.
func on_phase(phase: int, gifts: Array[String]) -> void:
	_telemetry.show_mark(true)
	_banner.announce(phase, gifts)
	_play_reward(WAKE_SOUND)

## The name of an island stands on the screen.
func greeting() -> bool:
	return _arrival.visible

func announcing() -> bool:
	return _banner.is_busy() or attack.is_busy() or arcane.is_busy() or _staged

# --- Magic ---

func connect_magic(caster: MagicCaster, form: AstralForm) -> void:
	_telemetry.add_child(magic)
	magic.setup(self, caster, form)
	form.refused.connect(func(reason: String) -> void: _telemetry.notify(reason, CinemaBars.VIOLET, 2))
	var mastery := caster.mastery
	mastery.experienced.connect(func(amount: int, _reason: String) -> void: magic.show_gain(amount))
	mastery.level_reached.connect(on_magic_level)
	mastery.ability_unlocked.connect(on_magic_ability)

func on_magic_level(level: int) -> void:
	var grown := progress.magic.rules.growth_at(level)
	if grown != null:
		arcane.announce("MAGIC MASTERY %d — %s" % [level, grown.area_title.to_upper()], grown.area_words, grown.emblem, 4.6)
	else:
		var fire := progress.magic.rules.abilities[0]
		arcane.announce("MAGIC MASTERY %d" % level, "Your %s hits harder: %.1f, and it was %.1f." % [fire.title, fire.damage_at(level), fire.damage_at(level - 1)], null, 3.2)
	_play_reward(LEVEL_SOUND)

func on_magic_ability(ability: MagicAbility) -> void:
	# The first one belongs to the awakening.
	if ability.from_awakening:
		return
	arcane.announce("ABILITY UNLOCKED — %s" % ability.title.to_upper(),
		"Press %s to use it." % ability.controls if ability.usable() else "It is yours. How to use it will show itself in a later chapter.", ability.emblem, 6.0)
	_play_reward(UNLOCK_SOUND)

## What stands in the dark bar below a scene: its name and the keys that work.
func explain_scene(words := "", keys := [["E", "Skip"]]) -> void:
	_cinema.explain(words, keys)

## Takes everything off the screen that was being announced.
func clear_news() -> void:
	arcane.clear()
	_banner.clear()
	attack.clear()
	narrator.open(true)
	narrator.hush()
	title_card("", "")
	_telemetry.forget_notice()

## During a scene there are only dark bars and the picture.
func set_scene(on: bool) -> void:
	_staged = on
	TrailNPC.nameless = on
	_show_prompt()
	_cinema.turn(on)
	if _fixture_motion and _fixture_motion.is_valid():
		_fixture_motion.kill()
	_fixture_motion = create_tween().set_parallel(true)
	for part in _fixtures + [_telemetry, _corner]:
		_fixture_motion.tween_property(part, "modulate:a", 0.0 if on else 1.0, 0.45)

## Some news comes in from above, where the upper bar would hide it.
func leave_room(on: bool) -> void:
	_cinema.open_above = on

func title_card(title: String, line: String, tone := CinemaBars.VIOLET) -> void:
	_cinema.show_title(title, line, tone)

func on_violet_rift() -> void:
	_telemetry.notify("A violet rift opens   ·   Next to Owen", CinemaBars.VIOLET, 5)
	_play_reward(WAKE_SOUND)

func on_awakening() -> void:
	arcane.announce("MAGIC AWAKENED", "New Ability Unlocked — Fireball", preload("res://resources/magic/fireball.tres").emblem, 4.2, 1.1)

## The short explanation of magic, with moving pictures.
func show_primer(who: InteractionTarget = null) -> void:
	open_page("primer", "THE WIZARD" if who != null else "FIELD GUIDE", "The way of magic", page.is_empty(), 960.0)
	_kicker.modulate = CinemaBars.VIOLET
	primer = MagicPrimer.new()
	_body.add_child(primer)
	primer.setup(self, progress)
	primer.over.connect(close_primer)

func close_primer() -> void:
	resume_pressed.emit()

func connect_defense(runner: SunskipRunner, defense: IslandDefense) -> void:
	_telemetry.add_child(attack)
	attack.setup(self, runner, defense)

func connect_missions(runner: SunskipRunner, run: MissionRun) -> void:
	missions = run
	_telemetry.add_child(mission)
	mission.setup(self, runner, run)

func connect_center(runner: SunskipRunner, desk: CenterDesk) -> void:
	center = desk
	_telemetry.add_child(war_panel)
	war_panel.setup(self, runner, desk.war, desk.blade)

## Makes room for something right below the prompt.
func lift_prompt(height: float) -> void:
	var align := _prompt.get_parent() as Control
	align.offset_top = -190.0 - height
	align.offset_bottom = -111.0 - height
	_telemetry.crowded = height > 0.0

## The chapter and the next step, below the suns.
func connect_story(runner: SunskipRunner, guide: StoryGuide) -> void:
	_telemetry.add_child(story)
	_telemetry.move_child(story, 0)
	story.setup(self, runner, settings, guide)
	story.quiet = func() -> bool: return _lessons.visible or trials.active != null or missions != null and missions.inside or attack.is_open() or center != null and center.war.here()

func notify(words: String, tint := GameTheme.MINT, priority := 1) -> void:
	_telemetry.notify(words, tint, priority)

## Nothing is lost by leaving: Tharser sends the runner back to the same place.
func show_leave() -> void:
	open_page("leave", "MISSION %d" % missions.plan.level, "Leave the Drift?", page.is_empty(), 520.0)
	var words := "You can try this same mission again. Ask Tharser. It starts from the beginning."
	if missions.stage == MissionRun.Stage.LIT:
		words = "The anchor burns. This one is done."
	elif not missions.is_known(missions.plan):
		words = "Your friends go on without you. While they are here you can come back with J."
	_note(words)
	add_button("Stay here", _body, resume_pressed.emit).grab_focus()
	if missions.can_restart():
		add_button("Start over", _body, mission_restarted.emit)
	add_button("Back to Tharser", _body, mission_left.emit)

## One of the Hollow got through to the runner.
func on_hurt() -> void:
	flash(Color("#8d5cf0", 0.26))

func on_island_held(xp: int) -> void:
	attack.reward(xp)
	_play_reward(REWARD_SOUND)

func on_mission_done() -> void:
	_play_reward(REWARD_SOUND)

## The first sign of the Hollow, seen from far away.
func on_omen() -> void:
	attack.announce("The east turns grey", "Something drinks the color out of an island. Ask Tharser.", DefensePanel.DARK, 6.0)
	_play_reward(OMEN_SOUND)

func on_attack_elsewhere() -> void:
	_telemetry.notify("Wellspring is under attack   ·   Ask Tharser", MarkEmblem.LINE, 4)

func on_echo(id: String) -> void:
	_telemetry.notify("Echo   ·   " + Echoes.LIST[id][0], MarkEmblem.LINE, 4)

func on_pickup(_id: String, kind: String, xp: int) -> void:
	_telemetry.update_suns()
	_telemetry.show_mark(true)
	_telemetry.notify("%s   +%d Mastery XP" % [kind,xp],GameTheme.HONEY,2)
	_play_reward(TOKEN_SOUND)

func refresh_collection() -> void:
	_telemetry.update_suns()
	_telemetry.show_mark()

func _on_xp(id: String, amount: int) -> void:
	var stat := progress.attribute(id)
	_telemetry.notify("+%d %s XP" % [amount,stat.name])

func _on_level(id: String, level: int) -> void:
	_telemetry.notify("%s   ·   Lv %d%s" % [progress.attribute(id).name, level, "   ·   Your weapons hit harder" if id == "mastery" else ""],GameTheme.HONEY,2)
	_play_reward(REWARD_SOUND)

func _on_unlock(id: String) -> void:
	_telemetry.notify("Unlocked   ·   %s" % progress.skill_info(id).name,GameTheme.HONEY,4)
	_play_reward(REWARD_SOUND)

func _on_combo(score: int, xp: int) -> void:
	var text := "%d-point combo   +%d XP" % [score,xp] if xp > 0 else "%d-point combo" % score
	_telemetry.notify(text, GameTheme.MINT, 2)
	_play_reward(REWARD_SOUND)

func _play_reward(stream: AudioStream) -> void:
	_reward_sound.stream = stream
	_reward_sound.play()

func show_settings() -> void:
	open_page("settings", "SUNSKIP", "Settings", page.is_empty(), 940.0)
	var columns := make_row(44)
	columns.alignment = BoxContainer.ALIGNMENT_BEGIN
	_body.add_child(columns)
	var left := _settings_column(columns, "Sound and controls")
	var right := _settings_column(columns, "Picture and help")
	_volume("MasterVolume", "Master volume", &"master", left)
	_volume("MusicVolume", "Music", &"music", left)
	_volume("EffectsVolume", "Sound effects", &"effects", left)
	_volume("AmbienceVolume", "Wind, water and birds", &"ambience", left)
	add_slider("Mouse sensitivity", 0.25, 2.50, settings.sensitivity,
		func(value: float) -> void:
			settings.sensitivity = value
			settings_changed.emit(), "", left).name = "Sensitivity"
	add_toggle("Tutorial hints", settings.hints, func(enabled: bool) -> void:
		settings.hints = enabled
		settings_changed.emit(), right).name = "Hints"
	_choice("Story in sight", func() -> String: return StoryCard.NAMES[settings.guidance],
		func() -> void: settings.guidance = (settings.guidance + 1) % StoryCard.NAMES.size(), right)
	_choice("Motion blur", func() -> String: return MotionBlur.NAMES[settings.blur],
		func() -> void: settings.blur = (settings.blur + 1) % MotionBlur.NAMES.size(), right)
	add_toggle("Camera and speed effects", settings.motion, func(enabled: bool) -> void:
		settings.motion = enabled
		settings_changed.emit(), right).name = "Motion"
	_picture_settings(right)
	_daylight()
	add_button("Back", _body, leave_settings).name = "Back"

func _settings_column(parent: Control, title: String) -> VBoxContainer:
	var column := make_stack(12)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_stretch_ratio = 1.0
	parent.add_child(column)
	column.add_child(make_text(title, 16, GameTheme.HONEY, true))
	return column

func _volume(id: String, label: String, setting: StringName, parent: Control) -> void:
	add_slider(label, 0.0, 1.0, settings.get(setting),
		func(value: float) -> void:
			settings.set(setting, value)
			settings_changed.emit(), "", parent).name = id

func add_toggle(label: String, on: bool, callback: Callable, parent: Control = _body) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.text = label
	toggle.button_pressed = on
	toggle.toggled.connect(func(enabled: bool) -> void:
		_sound.play()
		callback.call(enabled))
	parent.add_child(toggle)
	return toggle

func _note(words: String) -> void:
	var note := make_text(words, 16, GameTheme.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(note)

func _picture_settings(parent: Control) -> void:
	var qualities := ["Automatic"] + PictureQuality.NAMES
	_choice("Picture quality", func() -> String: return qualities[settings.quality + 1],
		func() -> void: settings.quality = (settings.quality + 2) % qualities.size() - 1, parent)
	_choice("Frames per second", func() -> String: return "Shown" if settings.show_fps else "Hidden",
		func() -> void: settings.show_fps = not settings.show_fps, parent)

## Day and night by themselves, or one moment that stays: a button for the usual
## ones and a slider for everything in between.
func _daylight() -> void:
	var box := make_stack(8)
	box.name = "Daylight"
	_body.add_child(box)
	box.add_child(make_text("Time of day", 16, GameTheme.HONEY, true))
	var line := make_row(8)
	box.add_child(line)
	var group := ButtonGroup.new()
	var buttons := {}
	for title: String in [DAY_MOVES] + SkyMood.MOMENTS.keys():
		var button := add_button(title, line, func() -> void: pass)
		button.name = title.to_pascal_case()
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 17)
		buttons[title] = button
	group.allow_unpress = true
	# The night is not cut in two: the slider runs from one sunrise to the next.
	var clock := add_slider("Exact time", DAWN, DAWN + 23.75, 0.0, func(_value: float) -> void: pass, "%.2f", box)
	clock.name = "Clock"
	var slider := clock.get_child(1) as HSlider
	var words := clock.get_child(0).get_child(1) as Label
	slider.step = 0.25
	var show := func() -> void:
		slider.set_value_no_signal(fposmod(settings.hour - DAWN, 24.0) + DAWN)
		words.text = "Moves by itself" if settings.day_moves else SkyMood.clock_words(settings.hour)
		slider.modulate.a = 0.55 if settings.day_moves else 1.0
		for title: String in buttons:
			var on: bool = settings.day_moves if title == DAY_MOVES else not settings.day_moves and is_equal_approx(settings.hour, SkyMood.MOMENTS[title])
			(buttons[title] as Button).set_pressed_no_signal(on)
	for title: String in buttons:
		(buttons[title] as Button).pressed.connect(func() -> void:
			settings.day_moves = title == DAY_MOVES
			if not settings.day_moves:
				settings.hour = SkyMood.MOMENTS[title]
			show.call()
			picture_changed.emit())
	slider.value_changed.connect(func(value: float) -> void:
		settings.day_moves = false
		settings.hour = fposmod(value, 24.0)
		show.call()
		picture_changed.emit())
	show.call()

## A setting with a few values. A press moves on to the next one.
func _choice(label: String, value: Callable, next: Callable, parent: Control) -> void:
	var line := make_row(9)
	parent.add_child(line)
	var title := make_text(label, 18, GameTheme.IVORY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var button := add_button(value.call(), line, func() -> void: pass)
	button.custom_minimum_size = Vector2(170.0, 40.0)
	button.pressed.connect(func() -> void:
		next.call()
		button.text = value.call()
		picture_changed.emit())

func on_quality(level: String) -> void:
	_telemetry.notify("Picture quality   ·   %s" % level, GameTheme.HONEY, 4)

func leave_settings() -> void:
	settings_closed.emit()
	if online != null and online.at_title:
		online.show_title()
	else:
		show_pause()

func show_interaction(target: InteractionTarget) -> void:
	open_page("conversation", target.title.to_upper(), target.speaker if not target.speaker.is_empty() else target.title, true, 760.0)
	_kicker.modulate = target.accent
	_speech(target.message)
	add_button("Close", _body, resume_pressed.emit).grab_focus()

## A page with answers to pick from. Each choice is a label and a callable.
func show_dialogue(target: InteractionTarget, text: String, choices: Array) -> void:
	if conversation != null:
		conversation.interrupted = show_dialogue.bind(target, text, choices)
	_make_dialogue(target, "", text, choices)

## What somebody says to a question that was typed.
func show_answer(target: InteractionTarget, asked: String, text: String, choices: Array) -> void:
	_make_dialogue(target, asked, text, choices)

func _make_dialogue(target: InteractionTarget, asked: String, text: String, choices: Array) -> void:
	open_page("dialogue", target.title.to_upper(), target.speaker, page.is_empty(), 760.0)
	_kicker.modulate = target.accent
	if not asked.is_empty():
		var said := make_text("“%s”" % asked, 16, GameTheme.MUTED)
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		said.custom_minimum_size.x = 680.0
		_body.add_child(said)
	_speech(text)
	# From three answers on they stand in two columns, so the island stays in view.
	var answers: Container = GridContainer.new() if choices.size() > 2 else make_stack(8)
	if answers is GridContainer:
		answers.columns = 2
		answers.add_theme_constant_override("h_separation", 8)
		answers.add_theme_constant_override("v_separation", 8)
	_body.add_child(answers)
	for i in choices.size():
		var button := add_button(choices[i][0], answers, choices[i][1])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i == 0:
			button.grab_focus()
	_offer_question(target)

## A place to type, for whoever has ears for it. T goes there.
func _offer_question(target: InteractionTarget) -> void:
	_question = null
	if conversation == null or not conversation.listens(target):
		return
	var line := make_row(9)
	_body.add_child(line)
	line.add_child(make_key("T", GameTheme.KEY, GameTheme.IVORY))
	_question = LineEdit.new()
	_question.name = "Question"
	_question.placeholder_text = "Ask something in your own words"
	_question.max_length = Conversation.LONGEST
	_question.custom_minimum_size.y = 40.0
	_question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_question.add_theme_font_size_override("font_size", 17)
	line.add_child(_question)
	_question.text_submitted.connect(func(words: String) -> void:
		if not words.strip_edges().is_empty():
			play_page()
			conversation.ask(target, words)
			start_question())

## Puts the cursor in the place to type. Says whether there is one.
func start_question() -> bool:
	if not is_instance_valid(_question) or not _question.is_inside_tree() or not page in ["dialogue", "training"]:
		return false
	_question.edit()
	return true

## Words appear as if they are being said. Nobody has to wait for them.
func _speech(text: String) -> void:
	var message := make_text(text, 21, GameTheme.IVORY)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 680.0
	message.add_theme_constant_override("line_spacing", 4)
	_body.add_child(message)
	message.visible_ratio = 0.0
	create_tween().bind_node(message).tween_property(message, "visible_ratio", 1.0, clampf(text.length() / 260.0, 0.25, 1.3))

func close_dialogue() -> void:
	play_voice(PART)
	resume_pressed.emit()

func choose_focused() -> void:
	var button := get_viewport().gui_get_focus_owner() as Button
	if button != null:
		button.pressed.emit()

## A short wash of color over the picture.
func flash(tint: Color) -> void:
	if _veil_motion and _veil_motion.is_valid():
		_veil_motion.kill()
	_veil.color = tint
	_veil.modulate.a = 1.0
	_veil.show()
	_veil_motion = create_tween()
	_veil_motion.tween_property(_veil, "modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_veil_motion.tween_callback(_veil.hide)

func play_voice(stream: AudioStream, depth := 1.0) -> void:
	_voice.stream = stream
	_voice.pitch_scale = randf_range(0.96, 1.05) * depth
	_voice.play()

func release_pointer() -> void:
	get_viewport().gui_release_focus()

func show_island(place: String) -> void:
	_place.text = IslandAtlas.title(place)
	_greet_island()
	_lessons.visible = place == TutorialJourney.SCHOOL and not progress.tutorial_done()
	for id: String in TutorialJourney.LESSONS:
		if not progress.lessons.has(id):
			_lesson_title.text = "%d / %d   %s" % [progress.lessons.size(), TutorialJourney.LESSONS.size(), TutorialJourney.LESSONS[id][0]]
			_lesson_tip.text = TutorialJourney.LESSONS[id][1]
			break

func on_lesson(title: String, count: int) -> void:
	_telemetry.notify("Lesson %d done   ·   %s" % [count, title], GameTheme.MINT, 3)
	_play_reward(REWARD_SOUND)
	show_island(TutorialJourney.SCHOOL)

func on_tutorial_finished() -> void:
	_telemetry.notify("Training complete   ·   Return to Tharser", GameTheme.HONEY, 5)

func hide_page(at_once := false) -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	page = ""
	release_pointer()
	_show_prompt()
	_corner.show()
	_telemetry.show()
	if not at_once:
		_greet_island()
	if at_once or not _modal_center.visible:
		_overlay.hide()
		_modal_center.hide()
		return
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_modal_center, "modulate:a", 0.0, 0.12)
	_anim.tween_property(_overlay, "modulate:a", 0.0, 0.16)
	_anim.chain().tween_callback(_modal_center.hide)
	_anim.tween_callback(_overlay.hide)

## The name of an island, once, when somebody sets foot on it.
func _greet_island() -> void:
	if not page.is_empty() or _announced == _place.text:
		return
	if _banner.is_busy() or attack.is_busy() or arcane.is_busy():
		# One great word at a time.
		if not _patient:
			_patient = true
			get_tree().create_timer(0.4).timeout.connect(func() -> void:
				_patient = false
				_greet_island())
		return
	_announced = _place.text
	if _place.text in [IslandAtlas.title(BeyondLayout.ID), IslandAtlas.title(Drift.ID), IslandAtlas.title(NightLayout.ID)]:
		# Those introduce themselves.
		if _arrival_motion and _arrival_motion.is_valid():
			_arrival_motion.kill()
		_arrival.hide()
		return
	if _arrival_motion and _arrival_motion.is_valid():
		_arrival_motion.kill()
	_arrival.text = _announced
	_arrival.modulate.a = 0.0
	_arrival.show()
	_arrival_motion = create_tween().set_trans(Tween.TRANS_SINE)
	_arrival_motion.tween_interval(0.35)
	_arrival_motion.tween_property(_arrival, "modulate:a", 1.0, 0.7)
	_arrival_motion.tween_interval(1.7)
	_arrival_motion.tween_property(_arrival, "modulate:a", 0.0, 0.9)
	_arrival_motion.tween_callback(_arrival.hide)

## Pages for playing together are built elsewhere, with the same parts.
func connect_online(session: NetSession) -> void:
	online = OnlineMenu.new()
	add_child(online)
	online.setup(self, session, settings)
	session.notice.connect(func(text: String, good: bool) -> void:
		_telemetry.notify(text, GameTheme.MINT if good else GameTheme.HONEY, 4))

func page_body() -> VBoxContainer:
	return _body

## A sound of the story, not of the menus.
func play_sound(stream: AudioStream) -> void:
	_play_reward(stream)

func play_ui() -> void:
	_sound.stream = UI_SOUND
	_sound.play()

func play_page() -> void:
	_sound.stream = PAGE_SOUND
	_sound.play()

func _create_location() -> void:
	var plate := make_card(screen, GameTheme.GLASS, GameTheme.EDGE, 9, 13, 8)
	plate.position = Vector2(30, 30)
	_fixtures.append(plate)
	var row := make_row(10)
	plate.add_child(row)
	var icon := TextureRect.new()
	icon.texture = LOGO
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(46, 46)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var words := make_stack(-2)
	row.add_child(words)
	var game_name := make_text("SUNSKIP", 11, GameTheme.HONEY, true)
	words.add_child(game_name)
	_place = make_text("Willow Run", 27, GameTheme.IVORY, true)
	words.add_child(_place)

func _create_stamina() -> void:
	var box := make_card(screen, GameTheme.GLASS, GameTheme.EDGE, 9, 16, 10)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.offset_left = 30
	box.offset_right = 282
	box.offset_top = -84
	box.offset_bottom = -27
	_fixtures.append(box)
	var column := make_stack(8)
	box.add_child(column)
	var row := make_row(13)
	column.add_child(row)
	var title := make_text("STAMINA", 13, GameTheme.IVORY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_rate = make_text("100%", 15, GameTheme.HONEY, true)
	row.add_child(_rate)
	_stamina = StaminaMeter.new()
	column.add_child(_stamina)

func _create_lessons() -> void:
	_lessons = make_card(screen, GameTheme.GLASS, GameTheme.EDGE, 9, 15, 9)
	_lessons.position = Vector2(30, 206)
	_lessons.custom_minimum_size.x = 292.0
	var lines := make_stack(2)
	_lessons.add_child(lines)
	lines.add_child(make_text("TRAINING", 13, GameTheme.HONEY, true))
	_lesson_title = make_text("", 18, GameTheme.IVORY, true)
	lines.add_child(_lesson_title)
	_lesson_tip = make_text("", 15, GameTheme.MINT)
	lines.add_child(_lesson_tip)
	_lessons.hide()

func _create_veil() -> void:
	_veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_veil.hide()
	screen.add_child(_veil)

func _create_prompt() -> void:
	var align := CenterContainer.new()
	align.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	align.offset_top = -190
	align.offset_bottom = -111
	align.mouse_filter = Control.MOUSE_FILTER_IGNORE
	screen.add_child(align)
	_prompt = make_card(align, Color(GameTheme.PANEL, 0.86), GameTheme.EDGE, 9, 16, 9)
	var row := make_row(11)
	_prompt.add_child(row)
	row.add_child(make_key("E", Color("#e0b566"), GameTheme.WELL))
	_prompt_label = make_text("Interact", 23, GameTheme.IVORY, true)
	row.add_child(_prompt_label)
	_prompt.hide()

func _create_controls() -> void:
	_corner = make_card(screen, Color(GameTheme.GLASS, 0.5), Color(GameTheme.EDGE, 0.18), 8, 12, 6)
	_corner.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_corner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_corner.position -= Vector2(30, 27)
	var keys := make_row(16)
	_corner.add_child(keys)
	keys.add_child(add_key_line("P", "Field guide"))
	keys.add_child(add_key_line("ESC", "Menu"))

func _create_arrival() -> void:
	_arrival = make_text("", 58, GameTheme.IVORY, true)
	_arrival.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_arrival.add_theme_color_override("font_shadow_color", Color(0.02, 0.04, 0.09, 0.75))
	_arrival.add_theme_constant_override("shadow_offset_y", 3)
	_arrival.add_theme_constant_override("shadow_outline_size", 14)
	screen.add_child(_arrival)
	_arrival.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_arrival.offset_top = 176
	var rule := OrnateRule.new()
	rule.strength = 0.8
	_arrival.add_child(rule)
	rule.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	rule.offset_left = -210
	rule.offset_right = 210
	rule.offset_top = 4
	rule.offset_bottom = 16
	_arrival.hide()

func _create_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = SHADE
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_overlay)

	_modal_center = make_stack(0)
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_modal_center)
	_modal_panel = OrnateFrame.new()
	_modal_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var style := GameTheme.card(GameTheme.PANEL, Color(GameTheme.HONEY, 0.22), 12, 36, 28)
	style.shadow_color = Color(0.0, 0.01, 0.04, 0.55)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 9)
	_modal_panel.add_theme_stylebox_override("panel", style)
	_modal_center.add_child(_modal_panel)
	_content = make_stack(8)
	_modal_panel.add_child(_content)
	_kicker = make_text("", 13, GameTheme.HONEY, true)
	_content.add_child(_kicker)
	_title = make_text("", 40, GameTheme.IVORY, true)
	_content.add_child(_title)
	for label: Label in [_kicker, _title]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(OrnateRule.new())
	_body = make_stack(10)
	_content.add_child(_body)
	hide_page(true)

func open_page(name: String, kicker: String, title: String, animate: bool, width := 505.0) -> void:
	if name == "title":
		_announced = ""
	var turning := name != page
	var talking := name in ["dialogue", "conversation"]
	page = name
	_prompt.hide()
	_corner.hide()
	_telemetry.hide()
	_modal_panel.custom_minimum_size.x = width
	_modal_center.alignment = BoxContainer.ALIGNMENT_END if talking else BoxContainer.ALIGNMENT_CENTER
	_overlay.color = TALK_SHADE if talking else SHADE
	_overlay.show()
	_modal_center.show()
	if _anim and _anim.is_valid():
		_anim.kill()
	_modal_center.modulate.a = 1.0
	_overlay.modulate.a = 1.0
	_content.modulate.a = 1.0
	_rest(-38.0 if talking else 0.0)
	_kicker.text = kicker
	_kicker.modulate = GameTheme.HONEY
	_title.text = title
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if not (animate or turning):
		return
	_anim = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if animate:
		_modal_center.modulate.a = 0.0
		_overlay.modulate.a = 0.0
		var rest := _modal_center.offset_top
		_anim.tween_property(_modal_center, "modulate:a", 1.0, 0.18)
		_anim.tween_property(_overlay, "modulate:a", 1.0, 0.2)
		_anim.tween_method(_rest, rest + 16.0, rest, 0.24)
	else:
		_content.modulate.a = 0.25
		_anim.tween_property(_content, "modulate:a", 1.0, 0.16)

func _rest(shift: float) -> void:
	_modal_center.offset_top = shift
	_modal_center.offset_bottom = shift

## Shows a percentage, or the value itself when a unit is given.
func add_slider(label: String, minimum: float, maximum: float, value: float, callback: Callable, unit := "", parent: Control = _body) -> VBoxContainer:
	var column := make_stack(0)
	parent.add_child(column)
	var line := make_row(9)
	column.add_child(line)
	var title := make_text(label, 18, GameTheme.IVORY)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var describe := func(amount: float) -> String:
		return "%d%%" % roundi(amount * 100.0) if unit.is_empty() else unit % amount
	var amount_label := make_text(describe.call(value), 16, GameTheme.HONEY, true)
	line.add_child(amount_label)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.01 if unit.is_empty() else 1.0
	slider.value = value
	slider.custom_minimum_size.y = 26.0
	slider.value_changed.connect(func(new_value: float) -> void:
		amount_label.text = describe.call(new_value)
		callback.call(new_value))
	column.add_child(slider)
	return column

func add_button(label: String, parent: Control, callback: Callable) -> Button:
	var button := RuneButton.new()
	button.text = label
	button.custom_minimum_size.y = 44.0
	button.add_theme_font_override("font", GameTheme.strong_font())
	button.pressed.connect(func() -> void:
		play_ui()
		callback.call())
	parent.add_child(button)
	return button

func add_key_line(key: String, words: String) -> HBoxContainer:
	var line := make_row(7)
	line.alignment = BoxContainer.ALIGNMENT_BEGIN
	line.add_child(make_key(key, GameTheme.KEY, GameTheme.IVORY))
	line.add_child(make_text(words, 15, GameTheme.MUTED))
	return line

func make_key(value: String, background: Color, tone: Color) -> PanelContainer:
	return GameTheme.key(value, background, tone)

func make_text(value: String, text_size: int, tone: Color, display := false) -> Label:
	return GameTheme.text(value, text_size, tone, display)

func make_card(parent: Control, fill: Color, edge: Color, radius: int, x: float, y: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", GameTheme.card(fill, edge, radius, x, y))
	parent.add_child(panel)
	return panel

func make_row(spacing: int) -> HBoxContainer:
	var container := HBoxContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_theme_constant_override("separation", spacing)
	container.alignment = BoxContainer.ALIGNMENT_CENTER
	return container

func make_stack(spacing: int) -> VBoxContainer:
	var container := VBoxContainer.new()
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.add_theme_constant_override("separation", spacing)
	return container
