extends SceneTree
## The mark, the phases and the past of Willow Run.

const SCENE := preload("res://scenes/main.tscn")
const STEP := 1.0 / 60.0

var _game: SunskipGame
var _runner: SunskipRunner
var _progress: ParkourProgress
var _count := 0
var _failed := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_progress = _game.progress
	_runner.automatic_simulation = false
	await _step(MoveCommand.new(), 12)

	_test_mark_on_body()
	await _test_flares()
	await _test_first_words()
	await _test_awakening()
	await _test_route()
	await _test_inscription()
	await _test_after_the_anchor()
	await _test_initiate()
	await _test_field_guide()
	await _test_saves()

	print("SUNSKIP LORE QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_mark_on_body() -> void:
	var mark := _runner.mark
	var body: MeshInstance3D = null
	for node in _runner.visual.model.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).skin != null:
			body = node
	_check(mark != null and mark.mesh != null and mark.skin == body.skin, "the mark moves with the same skeleton as the body")
	_check(mark.get_node(mark.skeleton) == _runner.visual.skeleton, "the mark is bound to the runner's own skeleton")
	var bones: PackedInt32Array = mark.mesh.surface_get_arrays(0)[Mesh.ARRAY_BONES]
	_check(body.skin.get_bind_name(bones[0]) == "Head", "the mark sits on the neck, below the head")
	_check(mark.phase == 1 and mark.essence == 0.0, "a new runner has a dormant mark")

func _test_flares() -> void:
	await _place(_game.valley.spawn_point.global_position)
	await _step(_input(Vector3.BACK, false, true), 1)
	await _step(_input(Vector3.BACK), 40)
	_check(_runner.mark.brightness() < 0.1, "an ordinary jump leaves the mark alone")
	_progress._unlocked["ground_dash"] = true
	_progress._unlocked["double_jump"] = true
	await _step(MoveCommand.new(), 20)
	var dash := _input(Vector3.BACK)
	dash.dash = true
	await _step(dash, 1)
	await _step(_input(Vector3.BACK), 6)
	_check(_runner.mark.brightness() > 0.5, "a dash lights up the mark")
	await _step(MoveCommand.new(), 110)
	_check(_runner.mark.brightness() < 0.1, "the light fades again")
	await _step(_input(Vector3.ZERO, false, true), 1)
	await _step(MoveCommand.new(), 12)
	await _step(_input(Vector3.ZERO, false, true), 1)
	await _step(MoveCommand.new(), 6)
	_check(_runner.mark.brightness() > 0.5, "a double jump lights up the mark")
	_progress._unlocked.clear()
	await _step(MoveCommand.new(), 60)

func _test_first_words() -> void:
	await _speak("Finn")
	_check("Stonebridge" in _said(), "Finn still gives directions")
	await _answer("Is there a path without a sign?")
	_check("broken arch" in _said() and "tarn" in _said(), "Finn knows where the old route begins")
	await _answer("I will have a look")
	_check(not paused and _game.hud.page.is_empty(), "the conversation with Finn ends")

	await _speak("Owen")
	_check("seen that blue before" in _said(), "Owen recognises the mark")
	await _answer("Have you always lived here?")
	_check("did not end in clouds" in _said() and _progress.story.has("wider_world"), "Owen remembers a bigger world")
	await _answer("What happened to it?")
	_check(_said().begins_with("...") and _progress.story.has("owen_silent"), "Owen stops talking when the attack comes up")
	await _answer("Leave him alone")
	var owen := _game.valley.resident("Owen")
	for i in 150:
		await process_frame
	var toward := _runner.global_position - owen.global_position
	var facing := -owen.global_basis.z
	_check(owen.is_turned_away() and Vector3(toward.x, 0, toward.z).normalized().dot(facing) < -0.5, "Owen turns his back")
	_key(KEY_E)
	await _wait(3)
	_check("Not now" in _said(), "Owen wants to be left alone for a while")
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page.is_empty(), "E walks away from him")
	owen.turn_away(0.0)
	_check(_progress.story.size() == 2, "two echoes found in the village")

	await _speak("Marcus")
	_check(_game.hud.page == "training" and "combo" in (_game.hud._body.get_child(0) as Label).text, "Marcus trains newcomers")
	_key(KEY_ESCAPE)
	await _wait(3)

	await _speak_to(_game.journey.guide.target)
	await _answer("Why am I here?")
	await _answer("What kind of monsters?")
	_check("Hollow" in _said() and "Essence" in _said(), "Tharser explains the Hollow")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_awakening() -> void:
	var suns := ExpansionLayout.tokens().keys()
	var before := _progress.essence()
	for i in 3:
		_progress.collect(suns[i])
	_check(_progress.essence() > before and is_equal_approx(_runner.mark.essence, _progress.essence()), "Trail Suns feed the mark")
	for id in ["steps", "vault", "slide", "crouch"]:
		_progress.learn(id)
	await _wait(5)
	_check(_progress.phase == 1, "three suns and four lessons are not enough")
	_game.pause()
	_progress.learn("gap")
	await _wait(5)
	_check(_progress.can_ascend() and _progress.phase == 1, "the mark waits while a page is open")
	_game.resume()
	_game.challenges.start(_game.challenges.lookup("speed"))
	await _wait(5)
	_check(_progress.phase == 1, "and while a trial is running")
	_game.challenges.clear()
	await _wait(3)
	await _quiet()
	_check(_progress.phase == 2 and _runner.mark.phase == 2, "the mark awakens")
	_check(_progress.has_skill("ground_dash") and _progress.has_skill("double_jump"), "The Awakened can dash and double jump")
	_check(not _progress.has_skill("wall_run"), "wall runs still have to wait")
	await _step(MoveCommand.new(), 20)
	_check(_game.hud.announcing() and _runner.mark.brightness() > 1.0 and not paused, "a banner shows it without stopping the game")
	var words := _labels(_game.hud._banner)
	_check("PHASE II" in words and "The Awakened" in words and "Double Jump" in words, "the banner names the phase and its abilities")
	await _step(MoveCommand.new(), 520)
	_check(not _game.hud._banner.is_busy(), "the banner leaves by itself")
	await _quiet()

	await _speak("Owen")
	_check("bright" in _said(), "Owen sees that the mark has grown")
	_key(KEY_ESCAPE)
	await _wait(3)
	await _speak("Finn")
	_check("glowing" in _said(), "Finn notices it too")
	_key(KEY_ESCAPE)
	await _wait(3)
	await _speak("Finn")
	_check("Stonebridge" in _said(), "after that Finn gives directions again")
	_key(KEY_ESCAPE)
	await _wait(3)
	# The way to magic has its own tests.
	_progress.magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true})
	_progress.chronicle.tell("pieces")
	await _speak_to(_game.journey.guide.target)
	_check("felt your mark wake up" in _said(), "Tharser felt the mark wake up")
	await _step(MoveCommand.new(), 5)
	_key(KEY_ESCAPE)
	await _step(MoveCommand.new(), 5)
	_check(_runner.mark.resonance > 0.5, "the mark answers Tharser from close by")

## Out of the highland, over the stones and back again, with nothing but the
## moves that everybody has.
func _test_route() -> void:
	_progress._unlocked.clear()
	var stones: Array = ExpansionLayout.OLD_STONES
	var islet := ValleyGround.isle_at(ExpansionLayout.OLD_ANCHOR)
	await _place(ExpansionLayout.ground(ExpansionLayout.OLD_PATH[0], 0.1))
	for point: Vector2 in ExpansionLayout.OLD_PATH.slice(1):
		await _go(ExpansionLayout.ground(point), 0.7)
	_check(_near(ExpansionLayout.ground(ExpansionLayout.OLD_PATH[-1])), "the old paving leads through the arch")
	var landing := ExpansionLayout.ground(Vector2(-10.2, -57.8))
	var there := [stones[0], stones[1], stones[2], stones[3], landing]
	var names := ["the first stone", "the second stone, over the railing", "the third stone", "the pillar", "the island of the anchor"]
	for i in there.size():
		await _leap(there[i], i == 1)
		_check(_near(there[i]), "the runner reaches %s" % names[i])
		if not _near(there[i]):
			await _place(there[i] + Vector3.UP * 0.1)
	_check(ValleyGround.isle_at(Vector2(_runner.global_position.x, _runner.global_position.z)) == islet, "the old route ends at the anchor")
	var back := [stones[3], stones[2], stones[1], stones[0], ExpansionLayout.ground(Vector2(-5.6, -44.6))]
	for i in back.size():
		await _leap(back[i], i in [0, 3])
		_check(_near(back[i]), "the way back reaches %s" % ["the pillar", "the third stone", "the second stone", "the first stone", "the highland"][i])
		if not _near(back[i]):
			await _place(back[i] + Vector3.UP * 0.1)

	# Falling halfway brings the runner back to the last solid ground.
	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	_runner.place_at(ExpansionLayout.ground(ExpansionLayout.OLD_PATH[1], 0.1), 0.0)
	await _frames(40)
	_runner.global_position = Vector3(-7.6, 13.0, -52.8)
	_runner.reset_physics_interpolation()
	var rescued := [false]
	var watch := func() -> void: rescued[0] = true
	_runner.recovered.connect(watch)
	for i in 400:
		await _frames(1)
		if rescued[0]:
			break
	await _frames(20)
	_runner.recovered.disconnect(watch)
	_check(rescued[0] and _runner.is_on_floor() and _runner.global_position.distance_to(ExpansionLayout.ground(ExpansionLayout.OLD_PATH[1])) < 1.5,
		"a fall from the old route ends back on the highland")
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true

	var space := _game.get_world_3d().direct_space_state
	var tested := 0
	var matching := 0
	for ring in 8:
		for spoke in 20:
			var angle := (spoke + ring * 0.37) * TAU / 20.0
			var point := islet.center + Vector2.from_angle(angle) * (islet.rim(angle) - 0.7) * (ring + 0.5) / 7.5
			var expected := ValleyGround.height(point.x, point.y)
			tested += 1
			var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, expected + 0.45, point.y), Vector3(point.x, expected - 0.45, point.y), 1)
			if not space.intersect_ray(ray).is_empty():
				matching += 1
	_check(matching == tested, "the island of the anchor carries the runner everywhere (%d of %d)" % [matching, tested])

func _test_inscription() -> void:
	var route := _game.valley.old_route
	await _place(route.reading_spot() + Vector3.UP * 0.1)
	await _step(MoveCommand.new(), 30)
	_check(_runner.interactions.current == route.target, "the inscription can be read")
	_check(route.nearness() > 0.5 and _runner.mark.resonance > 0.5, "the mark answers the old stones")
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and "closed by our own hand" in _said(), "the inscription is worn but legible")
	_key(KEY_ESCAPE)
	await _wait(3)
	_check(not _progress.story.has("anchor") and not route._rift.visible, "reading alone wakes nothing")
	_key(KEY_E)
	await _wait(3)
	await _answer("Touch the symbol")
	_check(not paused and _game.hud.page.is_empty(), "touching the symbol closes the page")
	var lit := false
	var bright := 0.0
	for i in 170:
		await _step(MoveCommand.new(), 1)
		lit = lit or route._rift.visible
		bright = maxf(bright, _runner.mark.brightness())
	_check(lit and bright > 1.0, "for a moment the anchor and the mark light up")
	_check(not route._rift.visible, "the rift does not hold")
	_check(_progress.story.has("anchor"), "the empty anchor is written down")

func _test_after_the_anchor() -> void:
	await _speak("Finn")
	_check("all the way across" in _said(), "Finn asks what is up there")
	await _answer("A gate without a rift")
	_check("old well" in _said() and _progress.story.has("finn_gate"), "Finn keeps the gate off his map")
	await _answer("Good idea")
	await _speak("Finn")
	_check("Stonebridge" in _said(), "Finn does not ask twice")
	_key(KEY_ESCAPE)
	await _wait(3)

	await _speak("Owen")
	_check("up north" in _said(), "Owen sees where the runner has been")
	await _answer("I found a gate without a rift")
	_check("still standing" in _said() and _progress.story.has("owen_gate"), "Owen knows the gate")
	await _answer("I will ask him")
	await _speak_to(_game.journey.guide.target)
	_check("on your mind" in _said(), "Tharser sees that something is wrong")
	await _answer("I found an anchor without a rift")
	_check("list of every gate" in _said() and _progress.story.has("tharser_gate"), "the gate is missing from Tharser's list")
	await _answer("Our mark is on the stone, broken")
	await _answer("Who would leave it off your list?")
	_check("do not know" in _said(), "Tharser has no answer")
	await _answer("Be careful")
	await _speak("Owen")
	_check("honest one" in _said(), "Owen trusts Tharser a little more")
	await _answer("What are you not telling me?")
	await _answer("Leave him alone")
	_check(_progress.story.size() == 6 and Echoes.LIST.size() == 18, "every echo on Willow Run can be found (%d)" % _progress.story.size())

func _test_initiate() -> void:
	var suns := ExpansionLayout.tokens().keys()
	for i in 10:
		_progress.collect(suns[i])
	_progress.finish_challenge("speed", 60.0, "bronze")
	await _wait(4)
	_check(_progress.phase == 2, "one medal is not enough for an initiate")
	_progress.finish_challenge("precision", 60.0, "bronze")
	await _wait(4)
	_check(_progress.phase == 3 and _runner.mark.phase == 3, "ten suns, two medals and the old route make an Astral Initiate")
	_check(_progress.has_skill("wall_run") and _progress.has_skill("wall_jump") and _progress.has_skill("air_dash"), "initiates get their abilities right away")
	_check(not _progress.can_ascend(), "the next phase waits for a later chapter")
	await _step(MoveCommand.new(), 520)
	await _speak_to(_game.journey.guide.target)
	_check("initiate" in _said(), "Tharser speaks to an initiate")
	_key(KEY_ESCAPE)
	await _wait(3)
	await _speak("Marcus")
	_check("never seen" in (_game.hud._body.get_child(0) as Label).text, "Marcus has little left to teach")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_field_guide() -> void:
	_key(KEY_P)
	await _wait(3)
	_check(_game.hud.page == "journal", "P opens the Field guide")
	await _open_tab("The mark")
	var words := _labels(_game.hud._body)
	_check("PHASE III OF VII" in words and "Astral Initiate" in words and "Astral Essence" in words, "the Field guide shows phase and Essence")
	_check(not "Ascended" in words and not "Divine" in words, "later forms of the mark stay a secret")
	await _open_tab("Echoes")
	words = _labels(_game.hud._body)
	_check("%d of %d" % [_progress.story.size(), Echoes.LIST.size()] in words, "the Field guide counts the echoes")
	await _answer("Missing from the list")
	_check(Echoes.LIST["tharser_gate"][1] in _labels(_game.hud._body), "and keeps what was said")
	await _wait(4)
	_check(_game.hud._modal_panel.size.y < root.get_visible_rect().size.y, "the longest page fits on the screen")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_saves() -> void:
	var path := "user://lore-test-%d.json" % Time.get_ticks_usec()
	_progress._path = path
	_progress._schedule_save()
	_check(_progress.save_now(), "phase and echoes save")
	var probe := ParkourProgress.new()
	_game.add_child(probe)
	probe.configure(_runner, path)
	_check(probe.phase == 3 and probe.story.size() == _progress.story.size() and is_equal_approx(probe.essence(), _progress.essence()), "reloading keeps phase, echoes and Essence")
	probe._apply_state({"version": 1, "phase": 99, "story": ["anchor", "unknown", 7]})
	_check(probe.phase == AstralPath.PHASES.size() and probe.story.size() == 1, "nonsense in a save does no harm")
	probe._apply_state({"version": 1, "collected": ["a", "b", "c", "d"], "lessons": TutorialJourney.LESSONS.keys(), "unlocked": ["ground_dash"]})
	_check(probe.phase == 1 and probe.can_ascend(), "a save from before the mark catches up")
	var gifts := probe.ascend()
	_check(probe.phase == 2 and gifts == ["double_jump"], "abilities that were earned before are not handed out twice")
	probe.set_developer_mode(true)
	_check(not probe.remember("anchor") and not probe.can_ascend(), "practice mode leaves the story alone")
	probe.queue_free()
	for file in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_progress._path = ""
	_game.hud.developer_tools = true
	_game.hud.page = "reset"
	_game._reset_progress()
	_check(_runner.mark.phase == 1 and _runner.mark.essence == 0.0 and _progress.story.is_empty(), "starting over puts the mark back to sleep")
	_game.hud.developer_tools = false
	_game.resume()
	await _wait(3)

# --- Helpers ---

func _speak(speaker: String) -> void:
	await _speak_to(_game.valley.resident(speaker).target)

func _speak_to(target: InteractionTarget) -> void:
	var body := target.get_parent() as Node3D
	# Somebody else may come by first.
	for i in 6:
		await _place(body.global_position + Vector3(0, 0.1, 1.5))
		await _step(MoveCommand.new(), 12)
		if _runner.interactions.current == target:
			break
	var nearest := _runner.interactions.current
	_key(KEY_E)
	await _wait(3)
	if not _game.hud.page in ["dialogue", "training"] or nearest != target:
		_check(false, "%s starts talking (page '%s', closest is %s)" % [target.speaker, _game.hud.page, nearest.title + " " + nearest.speaker if nearest != null else "nobody"])

func _said() -> String:
	return (_game.hud._body.get_child(0) as Label).text if _game.hud.page == "dialogue" else ""

func _answer(choice: String) -> void:
	for node in _game.hud._body.find_children("*", "Button", true, false):
		if (node as Button).text == choice:
			(node as Button).pressed.emit()
			await _wait(4)
			return
	_check(false, "the choice \"%s\" is offered" % choice)

func _open_tab(title: String) -> void:
	for node in _game.hud._body.find_children("*", "Button", true, false):
		if (node as Button).text == title:
			(node as Button).pressed.emit()
	await _wait(4)

func _labels(parent: Node) -> String:
	var words := PackedStringArray()
	for node in parent.find_children("*", "Label", true, false):
		if not node.is_queued_for_deletion():
			words.append((node as Label).text)
	return "\n".join(words)

func _near(point: Vector3) -> bool:
	return _runner.is_on_floor() and _runner.global_position.distance_to(point) < 1.45

func _toward(point: Vector3) -> Vector3:
	return (point - _runner.global_position) * Vector3(1, 0, 1)

func _go(point: Vector3, within := 0.35) -> void:
	for i in 240:
		if _toward(point).length() < within:
			break
		await _step(_input(_toward(point).normalized()), 1)
	await _step(MoveCommand.new(), 14)

## Runs at the next foothold, jumps where the ground ends and steers in the air
## like a player would. With walk set the runner stays on the ground, such as on
## the narrow railing or for a small step down.
func _leap(point: Vector3, walk := false) -> void:
	var left := false
	for i in 260:
		var away := _toward(point)
		if away.length() < 0.30 and _runner.is_on_floor():
			break
		var heading := away.normalized() if away.length() > 0.22 else Vector3.ZERO
		if not _runner.is_on_floor() and _runner.global_position.y > point.y:
			# Where does this jump come down?
			var miss := away - _runner.velocity * Vector3(1, 0, 1) * _air_time(_runner.global_position.y - point.y)
			heading = miss.normalized() if miss.length() > 0.2 else Vector3.ZERO
		var command := _input(heading)
		if not walk and not left and _runner.is_on_floor():
			var ahead := _runner.global_position + away.normalized() * 0.34
			var ray := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * 0.3, ahead + Vector3.DOWN * 0.6, 1, [_runner.get_rid()])
			var ends := _runner.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			if ends or (away.length() < 1.35 and point.y > _runner.global_position.y + 0.5):
				command.jump = true
				left = true
		await _step(command, 1)
		if _runner.global_position.y < point.y - 6.0:
			break
	await _step(MoveCommand.new(), 14)

func _air_time(height: float) -> float:
	var speed := _runner.velocity.y
	var rising := _runner.tuning.rising_gravity
	var falling := _runner.tuning.falling_gravity
	if speed > 0.0:
		return speed / rising + sqrt((height + speed * speed / rising * 0.5) * 2.0 / falling)
	return (speed + sqrt(speed * speed + 2.0 * falling * height)) / falling

func _place(point: Vector3) -> void:
	_runner.place_at(point, 0.0)
	await _step(MoveCommand.new(), 8)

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
		await process_frame

## A chapter that begins may have its own words on the screen first.
func _quiet() -> void:
	for i in 900:
		if not _game.hud.attack.is_busy():
			break
		await _step(MoveCommand.new(), 1)
	await _step(MoveCommand.new(), 2)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _wait(count: int) -> void:
	for i in count:
		await process_frame

func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func _check(condition: bool, description: String) -> void:
	_count += 1
	if condition:
		print("PASS ", description)
	else:
		_failed += 1
		printerr("FAIL ", description)
