extends SceneTree
## Hopping, rifts, island detection, Tharser, sound, developer tools, tips, the
## time of day, the menus and older saves.

const SCENE := preload("res://scenes/main.tscn")
const STEP := 1.0 / 60.0
const SAVE := "user://update_08_test.json"
const LIMITS := Vector2(1600, 900)

var _game: SunskipGame
var _runner: SunskipRunner
var _journey: TutorialJourney
var _progress: ParkourProgress
var _count := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_forget_save()
	_test_old_saves()
	await _start()
	await _test_tips()
	await _test_hopping()
	await _test_falling()
	await _test_islands()
	await _test_travel()
	_test_sound()
	await _test_developer_tools()
	_test_days()
	await _test_pages()
	await _test_kept_tips()
	print("SUNSKIP 0.8 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget_save()
	await _frames(30)
	quit(0 if _failed == 0 else 1)

func _start() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = SAVE
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_runner.automatic_simulation = false
	_journey = _game.journey
	_progress = _game.progress
	await _step(MoveCommand.new(), 12)

# --- Tips ---

func _test_tips() -> void:
	var tips := _game.hints
	tips.pause_between = 0.2
	await _until(func() -> bool: return tips.current != null, 200)
	_check(tips.current != null and tips.current.id == "move" and _game.hud.hint.visible, "a new save starts with how to walk")
	await _step(_input(Vector3.BACK), 90)
	_check(_progress.hints.has("move"), "walking completes the first tip")
	await _until(func() -> bool: return tips.current != null, 200)
	_check(tips.current != null and tips.current.id == "look", "looking around comes next")
	_game.camera.orbit(Vector2(900, 0))
	await _until(func() -> bool: return tips.current != null and tips.current.id == "jump", 300)
	_check(_progress.hints.has("look") and tips.current != null and tips.current.id == "jump", "then jumping")
	await _step(_input(Vector3.ZERO, false, true), 1)
	await _step(MoveCommand.new(), 60)
	await _until(func() -> bool: return tips.current != null and tips.current.id == "sprint", 300)
	_check(_progress.hints.has("jump") and tips.current != null and tips.current.id == "sprint", "then sprinting")
	_game.preferences.hints = false
	await _step(MoveCommand.new(), 60)
	_check(tips.current == null and not _game.hud.hint.visible, "the switch in the settings takes the tip away")
	await _step(MoveCommand.new(), 300)
	_check(tips.current == null, "and no other one comes")
	_game.preferences.hints = true
	await _until(func() -> bool: return tips.current != null, 300)
	_check(tips.current != null and tips.current.id == "sprint", "switched on again, they go on where they stopped")
	tips.patience = 0.5
	tips.rest = 0.3
	await _step(MoveCommand.new(), 900)
	_check(_progress.hints.has("sprint"), "a tip nobody follows gives up after a few times")
	tips.patience = 16.0
	tips.rest = 45.0
	_check(_progress.save_now(), "the tips are saved")

func _test_kept_tips() -> void:
	var known := _progress.hints.keys()
	_check(_progress.save_now(), "the profile is saved")
	_game.queue_free()
	await _frames(10)
	await _start()
	_check(known.size() > 3 and _progress.hints.has_all(known), "a restart remembers every tip")
	await _step(MoveCommand.new(), 200)
	_check(_game.hints.current == null or not known.has(_game.hints.current.id), "and repeats none of them")

# --- Movement ---

func _test_hopping() -> void:
	_game.preferences.hints = false
	var tuning := _runner.tuning
	var flat := Vector3(0, 200, 0)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(20, 1, 400)
	floor_body.add_child(shape)
	_game.add_child(floor_body)
	floor_body.global_position = flat + Vector3.DOWN * 0.5
	await _place(flat + Vector3(0, 0.1, 190))
	await _step(_input(Vector3.FORWARD, true), 70)
	var sprint := _speed()
	_check(sprint > tuning.sprint_speed * 0.97, "sprint reaches %.2f m/s" % sprint)
	await _step(_input(Vector3.FORWARD, true, true), 1)
	var lowest := INF
	while not _runner.is_on_floor():
		await _step(_input(Vector3.FORWARD, true), 1)
		lowest = minf(lowest, _speed())
	_check(lowest > sprint * 0.98, "a jump and its landing keep the pace (lowest %.2f)" % lowest)
	var top := 0.0
	for hop in 14:
		await _step(_input(Vector3.FORWARD, true, true), 1)
		while not _runner.is_on_floor():
			await _step(_input(Vector3.FORWARD, true), 1)
			top = maxf(top, _speed())
	var limit := tuning.hop_limit * _progress.factor("speed")
	_check(_runner.hops >= 12 and top > sprint + 1.0, "hopping gains speed, up to %.2f" % top)
	_check(top <= limit + 0.15, "and stops at the limit of %.2f" % limit)
	await _step(_input(Vector3.FORWARD, true), 60)
	# All this hopping trains the runner, so a sprint may have become faster.
	_check(_speed() < tuning.sprint_speed * _progress.factor("speed") + 0.1, "running on brings it back to a sprint")
	await _step(_input(Vector3.FORWARD, true, true), 1)
	_check(_runner.hops == 0, "a jump long after landing is no hop")
	await _step(_input(Vector3.FORWARD, true), 4)
	var before := _speed()
	for i in 20:
		await _step(_input(Vector3(0.7, 0, -0.7), true), 1)
	_check(_speed() > before * 0.95 and _runner.velocity.x > 1.0, "the runner turns in the air without losing speed")
	floor_body.queue_free()

func _speed() -> float:
	return Vector2(_runner.velocity.x, _runner.velocity.z).length()

# --- Falling and rifts ---

func _test_falling() -> void:
	var rescues := [0]
	var count := func() -> void: rescues[0] += 1
	_runner.recovered.connect(count)
	_runner.automatic_simulation = true
	_runner.place_at(IslandAtlas.spot("willow").arrival_point(), 0.0)
	await _ticks(40)
	var safe := _runner.footing()
	var gone := Vector3(70, -4, 60)
	_runner.global_position = gone
	_runner.velocity = Vector3(3, -14, 0)
	await _until_ticks(func() -> bool: return _journey.travelling, 90)
	_check(_journey.travelling and _runner.carried, "a rift takes over the fall")
	_check(not _journey.passage.catch_fall(safe, 0.0) and not _journey.passage.travel(gone, IslandAtlas.spot("dawn"), Color.WHITE, Callable()),
		"nothing else can start a second crossing")
	var top := INF
	while not _journey.passage.went_through and top > -100.0:
		top = minf(top, _runner.global_position.y)
		await physics_frame
	_check(top < gone.y - 2.0, "the runner falls through it before anything moves them")
	await _until_ticks(func() -> bool: return not _journey.travelling, 300)
	await _ticks(60)
	_check(rescues[0] == 1 and _runner.is_on_floor() and _runner.global_position.distance_to(safe) < 1.5, "and stands on the last safe place, once")
	# The same place fails again at once.
	_runner.global_position = gone
	_runner.velocity = Vector3(0, -14, 0)
	await _until_ticks(func() -> bool: return rescues[0] == 2, 400)
	await _until_ticks(func() -> bool: return not _journey.travelling, 300)
	await _ticks(60)
	var landing := IslandAtlas.nearest("willow", safe).arrival_point()
	_check(rescues[0] == 2 and _runner.is_on_floor() and _runner.global_position.distance_to(landing) < 1.5, "a second fall leads to a landing spot instead")
	await _ticks(240)
	_check(rescues[0] == 2 and not _journey.travelling, "and there is no loop")
	_runner.recovered.disconnect(count)

# --- Islands and Tharser ---

func _test_islands() -> void:
	_check(ValleyGround.isles().filter(func(isle: SkyIsle) -> bool: return IslandAtlas.has(isle.id)).size() == IslandAtlas.ISLANDS.size() - 1 and IslandAtlas.has(CenterLayout.ID),
		"every entry of the atlas is an island in the world, or The Center")
	var space := _game.get_world_3d().direct_space_state
	for id: String in IslandAtlas.ISLANDS:
		for number in IslandAtlas.count(id):
			var spot := IslandAtlas.spot(id, number)
			_runner.place_at(spot.arrival_point(), spot.heading)
			await _ticks(50)
			var title := "%s, spot %d" % [IslandAtlas.title(id), number + 1]
			_check(_journey.place == id and _runner.is_on_floor() and _runner.global_position.distance_to(spot.arrival_point()) < 0.6,
				"%s: safe to arrive, and the game knows where the runner is (%s, %.2f m off)" % [title, _journey.place, _runner.global_position.distance_to(spot.arrival_point())])
			var body := PhysicsShapeQueryParameters3D.new()
			body.shape = CapsuleShape3D.new()
			(body.shape as CapsuleShape3D).radius = 0.42
			(body.shape as CapsuleShape3D).height = 1.9
			body.transform.origin = ExpansionLayout.ground(spot.stand()) + Vector3.UP * 1.25
			body.collision_mask = 1
			_check(space.intersect_shape(body, 1).is_empty(), "%s: room for Tharser" % title)
			if IslandAtlas.has_own_door(id):
				await _ticks(120)
				_check(_journey.post.island != id, "%s: Tharser stays away from it" % title)
				continue
			await _until_ticks(func() -> bool: return _journey.post.island == id and _journey.guide.target.enabled, 900)
			if id == "anchor":
				_check(_journey.post.island != id, "Tharser does not know the way to the Nameless Isle")
				continue
			_check(_journey.post.island == id and _game.find_children("*", "TrailNPC", true, false).filter(
				func(npc: TrailNPC) -> bool: return npc.profile.speaker == "Tharser").size() == 1, "%s: the one and only Tharser is there" % title)

func _test_travel() -> void:
	_runner.place_at(IslandAtlas.spot("gale").arrival_point(), 0.0)
	await _until_ticks(func() -> bool: return _journey.post.island == "gale" and _journey.guide.target.enabled, 900)
	_runner.place_at(_journey.guide.global_position + Vector3(0, 0.1, 0) + (_runner.global_position - _journey.guide.global_position).normalized() * 1.7, 0.0)
	await _ticks(20)
	_check(_runner.interactions.current == _journey.guide.target, "he can be spoken to on Gale Meadow")
	_check("dawn" in _journey.destinations() and "willow" in _journey.destinations() and not "gale" in _journey.destinations(), "and opens the way to the other islands")
	_journey.travel("willow")
	_check(_journey.travelling and not _game.hud._prompt.visible, "his rift takes the runner along")
	await _until_ticks(func() -> bool: return not _journey.travelling, 500)
	await _ticks(30)
	_check(_journey.place == "willow" and _journey.post.island == "willow" and _runner.is_on_floor(), "both arrive on Willow Run")
	var training := _game.valley.find_children("*", "Label3D", true, false).filter(func(sign: Label3D) -> bool:
		return IslandAtlas.island_at(sign.global_position + Vector3.DOWN) == "willow" and (sign.text.contains("SLIDE") or sign.text.contains("WALL")))
	_check(training.is_empty(), "no training signs are left on Willow Run")

# --- Sound ---

func _test_sound() -> void:
	var settings := _game.preferences
	var music := AudioServer.get_bus_index(&"Music")
	var effects := AudioServer.get_bus_index(&"Effects")
	_check(music > 0 and effects > 0, "music and sound effects have their own channel")
	var before := AudioServer.get_bus_volume_db(effects)
	settings.music = 0.2
	settings.apply(_game.camera)
	_check(absf(AudioServer.get_bus_volume_db(music) - linear_to_db(0.2)) < 0.05 and is_equal_approx(AudioServer.get_bus_volume_db(effects), before),
		"the music slider leaves the effects alone")
	settings.music = 0.0
	settings.apply(_game.camera)
	_check(AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(effects), "music at zero is silent")
	settings.music = 0.6
	settings.apply(_game.camera)
	var track := _game.soundtrack
	_check(track.is_playing() and Soundtrack.LAYERS.all(func(layer: AudioStream) -> bool:
		return is_equal_approx(layer.get_length(), Soundtrack.LAYERS[0].get_length())), "the layers of the music run together")
	track.mood = null
	var day := track.wanted_shares()
	track.mood = _game.valley.mood
	_check(day[1] + day[2] <= 1.0 and day[0] > 0.0, "day and night never play over each other")

# --- Developer tools ---

func _test_developer_tools() -> void:
	_runner.automatic_simulation = true
	_runner.place_at(IslandAtlas.spot("willow").arrival_point(), 0.0)
	await _ticks(40)
	var home := _runner.global_position
	_progress.save_now()
	var saved := JSON.stringify(_progress._snapshot())
	_game.developer.fly(true)
	_check(not _runner.flying, "no free flight outside developer mode")
	_game.pause()
	_game.hud.show_development()
	var page := _game.hud._body
	_check(page.find_child("Tabs", true, false).get_children().all(func(tab: Button) -> bool: return tab.disabled), "the tools wait for developer mode")
	(page.find_child("DeveloperMode", true, false) as CheckButton).button_pressed = true
	await _frames(3)
	(page.find_child("DeveloperPage", true, false) as DeveloperPage).show_tab("Runner")
	(page.find_child("FlightSpeed", true, false).get_child(1) as HSlider).value = 30.0
	(page.find_child("FreeFlight", true, false) as CheckButton).button_pressed = true
	_check(_game.developer.on and _runner.flying and is_equal_approx(_runner.tuning.fly_speed, 30.0), "developer mode opens flight and its speed")
	_game.resume()
	await _frames(12)
	_check(_game.hud.readout.visible and "Willow Run" in _game.hud.readout._lines.text and "Position" in _game.hud.readout._lines.text, "the readout shows place, speed and island")
	_runner.automatic_simulation = false
	var up := MoveCommand.new()
	up.holding_jump = true
	up.flight = Vector3.FORWARD
	await _step(up, 120)
	_check(_runner.global_position.y > home.y + 25.0 and _runner.velocity.length() < 31.0, "the runner flies at the chosen speed")
	await _step(MoveCommand.new(), 90)
	_check(_runner.velocity.length() < 0.2 and _runner.global_position.y > home.y + 25.0, "and hangs still without a key")
	_runner.automatic_simulation = true
	for id: String in IslandAtlas.ISLANDS:
		_game.developer.go(IslandAtlas.spot(id))
		await _ticks(3)
		_check(_journey.place == id and _runner.flying, "teleport to %s" % IslandAtlas.title(id))
	_progress.collect("qa_sun")
	_progress.learn("steps")
	_progress.meet_guide()
	_progress.remember("hollow_hunt")
	_progress.reward(50)
	_progress.know("qa_tip")
	_progress.defend(3)
	_key(KEY_F)
	await _ticks(3)
	_check(not _runner.flying, "F stops the flight")
	_game.developer.turn(false)
	await _ticks(20)
	_check(_runner.global_position.distance_to(home) < 0.8 and _journey.place == "willow" and not _runner.flying, "leaving it brings the runner back")
	_check(JSON.stringify(_progress._snapshot()) == saved, "and nothing of it is in the save")

# --- Time of day ---

func _test_days() -> void:
	var cycle: DayCycle = load("res://resources/day_cycle.tres")
	var darkest := INF
	var jump := 0.0
	var last := cycle.mood_at(0.0)
	var turned := 0.0
	for i in range(1, 24 * 60 + 1):
		var hour := fposmod(i / 60.0, 24.0)
		var mood := cycle.mood_at(hour)
		darkest = minf(darkest, mood.exposure * (mood.sun.get_luminance() * mood.sun_strength + mood.shade.get_luminance() * mood.shade_strength))
		jump = maxf(jump, absf(mood.exposure - last.exposure) + absf(mood.zenith.get_luminance() - last.zenith.get_luminance()) + absf(mood.shade_strength - last.shade_strength))
		if cycle.light_share(hour) > 0.02:
			turned = maxf(turned, cycle.light_way(hour).angle_to(cycle.light_way(fposmod((i - 1) / 60.0, 24.0))) if cycle.is_night(hour) == cycle.is_night(fposmod((i - 1) / 60.0, 24.0)) else 0.0)
		last = mood
		if cycle.light_way(hour).y <= 0.03:
			darkest = -1.0
	_check(jump < 0.03, "light and sky change without a jump (largest %.4f per minute)" % jump)
	_check(turned < deg_to_rad(1.5), "sun and moon travel smoothly (%.2f degrees per minute)" % rad_to_deg(turned))
	_check(darkest > 0.25, "the night stays light enough to run (%.2f)" % darkest)
	var held := true
	for i in 200:
		held = held and absf(cycle.phase_at(cycle.hour_at(i / 200.0)) - i / 200.0) < 0.001
	_check(held, "clock and hours agree")

# --- Menus ---

func _test_pages() -> void:
	root.content_scale_size = Vector2i(LIMITS)
	var hud := _game.hud
	var target := _journey.guide.target
	var pages := {
		"pause": _game.pause, "settings": hud.show_settings, "development": hud.show_development, "journal": hud.show_journal,
		"title": hud.online.show_title, "join": hud.online.show_join, "host": hud.online.show_host,
		"dialogue": hud.show_dialogue.bind(target, "A line of words. ".repeat(22), [["One", hud.close_dialogue], ["Two", hud.close_dialogue], ["Three", hud.close_dialogue], ["Four", hud.close_dialogue], ["Five", hud.close_dialogue]]),
		"result": hud.show_trial_result.bind({"title": "Test", "rating": "gold", "style": false, "elapsed": 9.0, "value": 9.0, "record": true, "practice": false, "xp": 10, "target": 0, "checkpoints": 3, "total": 3})
	}
	for id: String in pages:
		pages[id].call()
		await _frames(4)
		var panel := hud._modal_panel.get_global_rect()
		var free := Vector2(root.get_visible_rect().size)
		_check(hud.page == id and hud._modal_center.visible and panel.position.y >= 0.0 and panel.end.y <= free.y and panel.end.x <= free.x,
			"%s fits on the screen (%d of %d high)" % [id, panel.size.y, free.y])
		var lost := hud._body.find_children("*", "Button", true, false).filter(func(button: Button) -> bool:
			return button.is_visible_in_tree() and not panel.encloses(button.get_global_rect()))
		_check(lost.is_empty(), "%s keeps its buttons inside" % id)
	_game.developer.turn(true)
	hud.show_development()
	var tools := hud._body.find_child("DeveloperPage", true, false) as DeveloperPage
	var outside := []
	for tab: String in DeveloperPage.TABS:
		tools.show_tab(tab)
		# Every group and every chapter, because the longest one has to fit too.
		for part in 7 if tab == "Scenes" else (6 if tab == "Story" else 1):
			DeveloperPage.group = _game.developer.scenes.groups()[part] if tab == "Scenes" else ""
			DeveloperPage.chapter = part + 1
			tools.show_tab(tab)
			await _frames(3)
			var frame := hud._modal_panel.get_global_rect()
			if frame.position.y < 0.0 or frame.end.y > LIMITS.y or hud._body.find_children("*", "Button", true, false).any(func(button: Button) -> bool:
					return button.is_visible_in_tree() and not frame.encloses(button.get_global_rect())):
				outside.append("%s %d" % [tab, part])
	_check(outside.is_empty(), "every tab of the Developer Tools fits %s" % str(outside))
	_game.developer.turn(false)
	_game.resume()
	await _frames(30)
	_check(not hud._modal_center.visible and not hud._overlay.visible and root.gui_get_focus_owner() == null, "closing a page leaves nothing behind")

# --- Older saves ---

func _test_old_saves() -> void:
	var old := {"version": 1, "stats": {"mastery": {"level": 4, "xp": 12}, "speed": {"level": 3, "xp": 5}}, "unlocked": ["ground_dash", "double_jump"],
		"best_combo": 210, "collected": ["sun-a", "sun-b", "sun-c"], "records": {"speed": {"value": 9.5, "rating": "silver"}},
		"lessons": ["steps", "vault"], "met_guide": true, "story": [], "phase": 2, "defended": 1}
	var progress := ParkourProgress.new()
	progress._apply_state(old)
	_check(progress.attribute("mastery").level == 4 and progress.phase == 2 and progress.defended == 1 and progress.collected.size() == 3
		and progress.lessons.size() == 2 and progress.record("speed").rating == "silver" and progress.has_skill("double_jump"), "a save from 0.7 keeps everything")
	_check(progress.hints.has("move") and progress.hints.has("dash") and not progress.hints.has("hop") and not progress.hints.has("rift"), "and only gets tips about what is new")
	var again := ParkourProgress.new()
	again._apply_state(JSON.parse_string(JSON.stringify(progress._snapshot())))
	_check(again._snapshot().hash() == progress._snapshot().hash() or JSON.stringify(again._snapshot()) == JSON.stringify(progress._snapshot()), "saving and loading changes nothing")
	progress._apply_state({})
	_check(progress.hints.is_empty(), "a new profile starts with every tip")
	progress.free()
	again.free()

# --- Helpers ---

func _forget_save() -> void:
	for ending in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(SAVE + ending):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE + ending))

func _place(point: Vector3) -> void:
	_runner.place_at(point, 0.0)
	await _step(MoveCommand.new(), 10)

func _input(direction: Vector3, sprint := false, jump := false) -> MoveCommand:
	var command := MoveCommand.new()
	command.direction = direction
	command.sprint = sprint
	command.jump = jump
	return command

func _step(command: MoveCommand, ticks: int) -> void:
	for i in ticks:
		await physics_frame
		_runner.simulate(command, STEP)
		_runner._watch_footing(STEP)

func _until(done: Callable, limit: int) -> void:
	for i in limit:
		if done.call():
			return
		await _step(MoveCommand.new(), 1)

func _ticks(count: int) -> void:
	for i in count:
		await physics_frame

func _until_ticks(done: Callable, limit: int) -> void:
	for i in limit:
		if done.call():
			return
		await physics_frame

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)

func _check(condition: bool, description: String) -> void:
	_count += 1
	if condition:
		print("PASS  ", description)
	else:
		_failed += 1
		printerr("FAIL  ", description)
