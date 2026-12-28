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

const UI_SOUND := preload("res://assets/audio/ui.wav")
const TOKEN_SOUND := preload("res://assets/audio/sun_pickup.wav")
const REWARD_SOUND := preload("res://assets/audio/reward.wav")
const TRAVEL_SOUND := preload("res://assets/audio/dash.wav")
const WAKE_SOUND := preload("res://assets/audio/mark_wake.wav")
const OMEN_SOUND := preload("res://assets/audio/hollow_call.wav")
const LOGO := preload("res://assets/sunskip.svg")

@onready var screen: Control = $Screen

var settings: SunskipPreferences
var progress: ParkourProgress
var trials: ChallengeSession
var developer_tools := false
var online: OnlineMenu
var page := ""
var _display_font := GameTheme.heading_font()
var _stamina: StaminaMeter
var _rate: Label
var _prompt: PanelContainer
var _prompt_label: Label
var _hint: PanelContainer
var _overlay: ColorRect
var _modal_center: CenterContainer
var _modal_panel: PanelContainer
var _content: VBoxContainer
var _title: Label
var _kicker: Label
var _body: VBoxContainer
var _sound := AudioStreamPlayer.new()
var _reward_sound := AudioStreamPlayer.new()
var _telemetry := RunTelemetry.new()
var _active_target: InteractionTarget
var _anim: Tween
var _place: Label
var _lessons: PanelContainer
var _lesson_title: Label
var _lesson_tip: Label
var _veil := ColorRect.new()
var _veil_motion: Tween
var _banner := PhaseBanner.new()
var attack := DefensePanel.new()
var frames := FrameCounter.new()

func _ready() -> void:
	screen.theme = GameTheme.build()
	_sound.stream = UI_SOUND
	_sound.volume_db = -12.0
	_sound.bus = &"Effects"
	add_child(_sound)
	_reward_sound.volume_db = -12.0
	_reward_sound.bus = &"Effects"
	add_child(_reward_sound)
	_create_location()
	_create_stamina()
	_create_prompt()
	_create_controls()
	_create_lessons()
	screen.add_child(frames)
	screen.add_child(_banner)
	_banner.setup(self)
	_create_overlay()
	_create_veil()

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
	progress.save_failed.connect(func(message: String) -> void: _telemetry.notify(message, GameTheme.HONEY, 3))

func set_stamina(fraction: float, exhausted: bool) -> void:
	_stamina.update_value(fraction, exhausted)
	_rate.text = "%d%%" % roundi(fraction * 100.0)
	_rate.modulate = Color("#f0a184") if exhausted else GameTheme.HONEY

func set_target(target: InteractionTarget) -> void:
	_active_target = target
	_prompt.visible = target != null and page.is_empty()
	if target != null:
		_prompt_label.text = "Start " + target.title if target.has_meta(&"trial") else target.prompt

func show_pause() -> void:
	var opening := page.is_empty()
	open_page("pause", "SUNSKIP", "Paused", opening)
	add_button("Resume", _body, resume_pressed.emit).grab_focus()
	add_button("Settings", _body, show_settings)
	add_button("Quit game", _body, quit_pressed.emit)
	add_button("Field guide", _body, show_journal)
	var saved := add_button("Save progress", _body, save_pressed.emit)
	saved.name = "SaveProgress"
	if online != null:
		add_button("Play together", _body, online.show_together)
	if developer_tools:
		add_button("Development", _body, show_development)
	var controls := make_text("WASD  Move     Mouse  Look     Space  Jump\nShift  Sprint     Ctrl  Slide     C  Crouch     Alt  Walk\nQ  Dash     E  Interact     P  Field guide", 16, GameTheme.MUTED)
	controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(controls)

func show_journal(trainer: InteractionTarget = null, advice := "") -> void:
	var spoken_to := is_instance_valid(trainer)
	var title := trainer.speaker if spoken_to else "Field guide"
	open_page("training" if spoken_to else "journal",
		"PARKOUR TRAINER" if spoken_to else "WILLOW RUN", title, page.is_empty(), 963.0)
	if spoken_to:
		_body.add_child(make_text(advice, 17, GameTheme.MUTED))
	var journal := TrailJournal.new()
	_body.add_child(journal)
	journal.setup(progress, trials.routes)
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

func show_development() -> void:
	open_page("development", "SUNSKIP", "Development", false, 560.0)
	var practice := CheckButton.new()
	practice.text = "Practice with every ability"
	practice.button_pressed = progress.developer_unlock
	practice.toggled.connect(practice_changed.emit)
	_body.add_child(practice)
	_body.add_child(make_text("Practice keeps your saved XP, suns, and records intact.", 17, GameTheme.MUTED))
	add_button("Reset saved progress…", _body, show_reset)
	add_button("Back", _body, show_pause)

func show_reset(failed := false) -> void:
	open_page("reset", "DEVELOPMENT", "Reset progress?", false, 616.0)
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

func announcing() -> bool:
	return _banner.is_busy() or attack.is_busy()

func connect_defense(runner: SunskipRunner, defense: IslandDefense) -> void:
	_telemetry.add_child(attack)
	attack.setup(self, runner, defense)

## One of the Hollow got through to the runner.
func on_hurt() -> void:
	flash(Color("#8d5cf0", 0.26), 0.0)

func on_island_held(xp: int) -> void:
	attack.reward(xp)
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
	_telemetry.notify("%s   ·   Lv %d" % [progress.attribute(id).name,level],GameTheme.HONEY,2)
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
	open_page("settings", "SUNSKIP", "Settings", false)
	_slider("Mouse sensitivity", 0.25, 2.50, settings.sensitivity,
		func(value: float) -> void:
			settings.sensitivity = value
			settings_changed.emit())
	_slider("Master volume", 0.0, 1.0, settings.master,
		func(value: float) -> void:
			settings.master = value
			settings_changed.emit())
	_slider("Movement and interface", 0.0, 1.0, settings.effects,
		func(value: float) -> void:
			settings.effects = value
			settings_changed.emit())
	_slider("Environment volume", 0.0, 1.0, settings.ambience,
		func(value: float) -> void:
			settings.ambience = value
			settings_changed.emit())
	var shake := CheckButton.new()
	shake.text = "Camera and speed effects"
	shake.button_pressed = settings.motion
	shake.toggled.connect(func(enabled: bool) -> void:
		settings.motion = enabled
		settings_changed.emit()
		_sound.play())
	_body.add_child(shake)
	_picture_settings()
	add_button("Back", _body, leave_settings)

func _picture_settings() -> void:
	var qualities := ["Automatic"] + PictureQuality.NAMES
	_choice("Picture quality", func() -> String: return qualities[settings.quality + 1],
		func() -> void: settings.quality = (settings.quality + 2) % qualities.size() - 1)
	_choice("Light", func() -> String: return "Bright day" if settings.bright_day else "Evening",
		func() -> void: settings.bright_day = not settings.bright_day)
	_choice("Frames per second", func() -> String: return "Shown" if settings.show_fps else "Hidden",
		func() -> void: settings.show_fps = not settings.show_fps)

## A setting with a few values. A press moves on to the next one.
func _choice(label: String, value: Callable, next: Callable) -> void:
	var line := make_row(9)
	_body.add_child(line)
	var title := make_text(label, 17, GameTheme.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var button := add_button(value.call(), line, func() -> void: pass)
	button.custom_minimum_size = Vector2(150.0, 34.0)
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
	open_page("conversation", target.title.to_upper(), target.speaker if not target.speaker.is_empty() else target.title, true)
	_kicker.modulate = target.accent
	var message := make_text(target.message, 22, GameTheme.IVORY)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 432.0
	message.add_theme_constant_override("line_spacing", 6)
	_body.add_child(message)
	add_button("Close", _body, resume_pressed.emit).grab_focus()

## A page with answers to pick from. Each choice is a label and a callable.
func show_dialogue(target: InteractionTarget, text: String, choices: Array) -> void:
	open_page("dialogue", target.title.to_upper(), target.speaker, page.is_empty(), 640.0)
	_kicker.modulate = target.accent
	var message := make_text(text, 21, GameTheme.IVORY)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 570.0
	message.add_theme_constant_override("line_spacing", 6)
	_body.add_child(message)
	for i in choices.size():
		var button := add_button(choices[i][0], _body, choices[i][1])
		if i == 0:
			button.grab_focus()

func close_dialogue() -> void:
	resume_pressed.emit()

func choose_focused() -> void:
	var button := get_viewport().gui_get_focus_owner() as Button
	if button != null:
		button.pressed.emit()

## Fades to a color, runs the callable while everything is covered and fades back.
func flash(tint: Color, seconds: float, halfway := Callable()) -> void:
	if _veil.mouse_filter == Control.MOUSE_FILTER_STOP and not halfway.is_valid():
		# Somebody is on the way through a rift. That journey may not be cut off.
		return
	if _veil_motion and _veil_motion.is_valid():
		_veil_motion.kill()
	_veil.color = tint
	_veil.show()
	# While the screen fades out, nothing underneath can be clicked anymore.
	_veil.mouse_filter = Control.MOUSE_FILTER_STOP if halfway.is_valid() else Control.MOUSE_FILTER_IGNORE
	_veil.modulate.a = 0.0 if seconds > 0.0 else 1.0
	_veil_motion = create_tween()
	if seconds > 0.0:
		_veil_motion.tween_property(_veil, "modulate:a", 1.0, seconds).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	if halfway.is_valid():
		_veil_motion.tween_callback(halfway)
		_veil_motion.tween_callback(func() -> void: _veil.mouse_filter = Control.MOUSE_FILTER_IGNORE)
	_veil_motion.tween_property(_veil, "modulate:a", 0.0, 0.6).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	_veil_motion.tween_callback(_veil.hide)

func play_travel() -> void:
	_play_reward(TRAVEL_SOUND)
	get_viewport().gui_release_focus()

func show_island(place: String) -> void:
	_place.text = TutorialJourney.NAMES[place]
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

func hide_page() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()
	page = ""
	_overlay.hide()
	_modal_center.hide()
	_prompt.visible = is_instance_valid(_active_target)
	_hint.show()
	_telemetry.show()

## Pages for playing together are built elsewhere, with the same parts.
func connect_online(session: NetSession) -> void:
	online = OnlineMenu.new()
	add_child(online)
	online.setup(self, session, settings)
	session.notice.connect(func(text: String, good: bool) -> void:
		_telemetry.notify(text, GameTheme.MINT if good else GameTheme.HONEY, 4))

func page_body() -> VBoxContainer:
	return _body

func play_ui() -> void:
	_sound.play()

func _create_location() -> void:
	var plate := make_card(screen, Color(0.077, 0.172, 0.156, 0.91), GameTheme.EDGE, 16, 13, 9)
	plate.position = Vector2(30, 30)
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
	var game_name := make_text("SUNSKIP", 12, GameTheme.HONEY, true)
	words.add_child(game_name)
	_place = make_text("Willow Run", 27, GameTheme.IVORY, true)
	words.add_child(_place)

func _create_stamina() -> void:
	var box := make_card(screen, Color(0.071, 0.160, 0.151, 0.92), GameTheme.EDGE, 15, 16, 13)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.offset_left = 30
	box.offset_right = 282
	box.offset_top = -96
	box.offset_bottom = -27
	var column := make_stack(8)
	box.add_child(column)
	var row := make_row(13)
	column.add_child(row)
	var title := make_text("STAMINA", 16, GameTheme.IVORY, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title)
	_rate = make_text("100%", 15, GameTheme.HONEY, true)
	row.add_child(_rate)
	_stamina = StaminaMeter.new()
	column.add_child(_stamina)

func _create_lessons() -> void:
	_lessons = make_card(screen, Color(0.062, 0.145, 0.128, 0.91), GameTheme.EDGE, 14, 15, 9)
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
	_prompt = make_card(align, GameTheme.PANEL, GameTheme.EDGE, 14, 14, 9)
	var row := make_row(11)
	_prompt.add_child(row)
	row.add_child(make_key("E", Color("#f2c780"), Color("#244238")))
	_prompt_label = make_text("Interact", 23, GameTheme.IVORY, true)
	row.add_child(_prompt_label)
	_prompt.hide()

func _create_controls() -> void:
	_hint = make_card(screen, Color(0.074, 0.16, 0.148, 0.78), GameTheme.EDGE, 13, 11, 8)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -518
	_hint.offset_right = -30
	_hint.offset_top = -71
	_hint.offset_bottom = -27
	var keys := make_row(13)
	_hint.add_child(keys)
	for pair: Array in [["SPACE","Jump"], ["SHIFT","Sprint"], ["CTRL","Slide"], ["P","Field guide"]]:
		var group := make_row(5)
		keys.add_child(group)
		group.add_child(make_key(pair[0], Color("#365a4d"), GameTheme.IVORY))
		group.add_child(make_text(pair[1], 14, GameTheme.MUTED))

func _create_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.color = Color(0.027, 0.082, 0.071, 0.68)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_overlay)

	_modal_center = CenterContainer.new()
	_modal_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.add_child(_modal_center)
	var panel := make_card(_modal_center, GameTheme.PANEL, GameTheme.EDGE, 23, 31, 26)
	_modal_panel = panel
	panel.custom_minimum_size.x = 505.0
	var style := panel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	style.shadow_color = Color(0,0.07,0.05,0.55)
	style.shadow_size = 18
	style.shadow_offset = Vector2(0,9)
	panel.add_theme_stylebox_override("panel",style)
	_content = make_stack(10)
	panel.add_child(_content)
	_kicker = make_text("", 14, GameTheme.HONEY, true)
	_content.add_child(_kicker)
	_title = make_text("", 47, GameTheme.IVORY, true)
	_content.add_child(_title)
	var rule := HSeparator.new()
	rule.modulate = Color(0.70,0.87,0.74,0.44)
	_content.add_child(rule)
	_body = make_stack(12)
	_content.add_child(_body)
	hide_page()

func open_page(name: String, kicker: String, title: String, animate: bool, width := 505.0) -> void:
	page = name
	_prompt.hide()
	_hint.hide()
	_telemetry.hide()
	_modal_panel.custom_minimum_size.x = width
	_overlay.show()
	_modal_center.show()
	if _anim and _anim.is_valid():
		_anim.kill()
	_modal_center.modulate.a = 1.0
	_overlay.modulate.a = 1.0
	_kicker.text = kicker
	_kicker.modulate = GameTheme.HONEY
	_title.text = title
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	if animate:
		_modal_center.modulate.a = 0.0
		_overlay.modulate.a = 0.0
		_anim = create_tween().set_parallel(true)
		_anim.tween_property(_modal_center, "modulate:a", 1.0, 0.18)
		_anim.tween_property(_overlay, "modulate:a", 1.0, 0.17)

func _slider(label: String, minimum: float, maximum: float, value: float, callback: Callable) -> void:
	var column := make_stack(2)
	_body.add_child(column)
	var line := make_row(9)
	column.add_child(line)
	var title := make_text(label, 17, GameTheme.MUTED)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(title)
	var percent := make_text("%d%%" % roundi(value * 100.0), 16, GameTheme.HONEY, true)
	line.add_child(percent)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = 0.01
	slider.value = value
	slider.custom_minimum_size.y = 25.0
	slider.value_changed.connect(func(new_value: float) -> void:
		percent.text = "%d%%" % roundi(new_value * 100.0)
		callback.call(new_value))
	column.add_child(slider)

func add_button(label: String, parent: Control, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size.y = 46.0
	button.add_theme_font_override("font", _display_font)
	button.pressed.connect(func() -> void:
		_sound.play()
		callback.call())
	parent.add_child(button)
	return button

func make_key(value: String, background: Color, tone: Color) -> PanelContainer:
	var key := PanelContainer.new()
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.add_theme_stylebox_override("panel", GameTheme.card(background, Color.TRANSPARENT, 6, 6, 3))
	key.add_child(make_text(value, 14, tone, true))
	return key

func make_text(value: String, text_size: int, tone: Color, display := false) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", tone)
	label.add_theme_font_size_override("font_size", text_size)
	if display:
		label.add_theme_font_override("font", _display_font)
	return label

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
