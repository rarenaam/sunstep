extends SceneTree
## Floating islands: ground, bridges, falls, water and Tharser's tutorial.

const SCENE := preload("res://scenes/main.tscn")
const STEP := 1.0 / 60.0

var _game: SunskipGame
var _runner: SunskipRunner
var _journey: TutorialJourney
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
	_runner.automatic_simulation = false
	_journey = _game.journey
	await _step(MoveCommand.new(), 12)

	await _test_ground()
	await _test_crossings()
	await _test_falling()
	_test_water()
	await _test_guide()
	await _test_lessons()
	await _test_return()
	_test_saves()

	print("SUNSKIP ISLANDS QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_ground() -> void:
	var space := _game.get_world_3d().direct_space_state
	for isle: SkyIsle in ValleyGround.isles().slice(0, 4):
		var tested := 0
		var matching := 0
		for ring in 9:
			for spoke in 24:
				var angle := (spoke + ring * 0.37) * TAU / 24.0
				var point := isle.center + Vector2.from_angle(angle) * (isle.rim(angle) - 0.7) * (ring + 0.5) / 8.5
				var expected := ValleyGround.height(point.x, point.y)
				var slope := absf(ValleyGround.height(point.x + 0.5, point.y) - ValleyGround.height(point.x - 0.5, point.y)) \
					+ absf(ValleyGround.height(point.x, point.y + 0.5) - ValleyGround.height(point.x, point.y - 0.5))
				if slope > 1.0:
					continue
				tested += 1
				var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, expected + 0.45, point.y), Vector3(point.x, expected - 0.45, point.y), 1)
				if not space.intersect_ray(ray).is_empty():
					matching += 1
		_check(tested > 60 and matching == tested, "%s ground carries the runner at all %d sampled points (%d hit)" % [isle.id, tested, matching])
	for resident in _game.valley.residents + [_journey.guide]:
		var at: Vector3 = resident.global_position
		_check(ValleyGround.edge_margin(Vector2(at.x, at.z)) > 1.5
			and absf(at.y - ValleyGround.height(at.x, at.z)) < 0.05, "%s stands on solid ground" % resident.profile.speaker)

func _test_crossings() -> void:
	for crossing: Array in ExpansionLayout.SKY_BRIDGES:
		for way: Array in [[crossing[0], crossing[1]], [crossing[1], crossing[0]]]:
			var direction := Vector3(way[1].x - way[0].x, 0, way[1].y - way[0].y).normalized()
			await _place(ExpansionLayout.ground(way[0], 0.25))
			var lowest := INF
			for i in 200:
				await _step(_input(direction), 1)
				lowest = minf(lowest, _runner.global_position.y)
				if Vector2(_runner.global_position.x, _runner.global_position.z).distance_to(way[1]) < 0.7:
					break
			_check(Vector2(_runner.global_position.x, _runner.global_position.z).distance_to(way[1]) < 0.9 and lowest > -3.0,
				"sky bridge carries the runner to %s" % way[1])
	# Every trail can be walked from its first to its last point.
	for i in ValleyGround.TRAILS.size():
		var route: Array = ValleyGround.TRAILS[i]
		var reached := await _follow(route)
		_check(reached == route.size(), "trail %d can be walked from end to end (%d of %d points)" % [i, reached, route.size()])
	var top: Vector2 = ValleyGround.TRAILS[2][-1]
	_check(ValleyGround.height(top.x, top.y) > 12.0, "the highland trail climbs to the tarn")

func _test_falling() -> void:
	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	for edge: Array in [["willow", 1.95], ["dawn", 0.3], ["forest", 2.4]]:
		for isle in ValleyGround.isles():
			if isle.id != edge[0]:
				continue
			var inland := isle.edge_point(edge[1], 2.5)
			_runner.place_at(ExpansionLayout.ground(inland, 0.1), 0.0)
			await _frames(40)
			var beyond := isle.edge_point(edge[1], -4.0)
			_runner.global_position = Vector3(beyond.x, _runner.global_position.y, beyond.y)
			_runner.reset_physics_interpolation()
			var rescued := [false]
			var watch := func() -> void: rescued[0] = true
			_runner.recovered.connect(watch)
			for i in 300:
				await _frames(1)
				if rescued[0]:
					break
			await _frames(30)
			_runner.recovered.disconnect(watch)
			var at := Vector2(_runner.global_position.x, _runner.global_position.z)
			_check(rescued[0] and at.distance_to(inland) < 1.5 and _runner.is_on_floor(), "a fall from %s returns the runner to safe ground" % edge[0])
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true

func _test_water() -> void:
	var brook := _game.valley.get_node("Willow Brook") as ValleyBrook
	_check(brook.landings.size() >= 3 + ValleyBrook.SPRINGS.size(), "brook, tarn, school stream and springs all fall into the clouds")
	var wet := 0
	var total := 0
	for z in range(-32, 38, 2):
		total += 1
		if ValleyGround.height(ValleyGround.river_center(z), z) < ValleyBrook.WATER_LEVEL - 0.5:
			wet += 1
	_check(wet == total, "the brook has a continuous bed from waterfall to waterfall")
	for stream: Dictionary in ValleyGround.STREAMS:
		var dry := false
		for i in range(1, stream.points.size()):
			for t: float in [0.0, 0.5, 1.0]:
				var point: Vector3 = (stream.points[i - 1] as Vector3).lerp(stream.points[i], t)
				var place := Vector2(point.x, point.z)
				if ValleyGround.edge_margin(place) > 1.0 and ValleyGround.height(point.x, point.z) > stream.level - 0.2 and point.z != -36.4:
					dry = true
		_check(not dry, "stream at %.1f m stays above its bed" % stream.level)

## Back home on foot. Tharser follows, but nobody sees him move.
func _come_home() -> void:
	await _place(_game.valley.spawn_point.global_position)
	_game.camera.face(Vector3.FORWARD)
	var seen := 0
	for i in 600:
		var before := _journey.guide.global_position
		var watched := _game.camera.view.is_position_in_frustum(before + Vector3.UP) and before.distance_to(_runner.global_position) < TutorialJourney.SIGHT
		await _step(MoveCommand.new(), 1)
		if _journey.guide.global_position.distance_to(before) > 0.5 and watched and _journey.guide.model.visible:
			seen += 1
		if _journey.post.island == TutorialJourney.HOME and _journey.guide.target.enabled:
			break
	_check(_journey.post.island == TutorialJourney.HOME and seen == 0, "Tharser follows the runner home, and nobody sees him jump")

func _test_guide() -> void:
	await _come_home()
	_check(not _journey.at_school and _game.hud._place.text == "Willow Run", "the main island is recognized without a rift")
	await _place(_beside_guide())
	_check(_runner.interactions.current == _journey.guide.target, "Tharser can be approached near the spawn")
	_key(KEY_E)
	await _wait(3)
	_check(paused and _game.hud.page == "dialogue" and _game.hud._title.text == "Tharser" and _game.progress.met_guide, "E opens his introduction")
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and "UPPER" in (_game.hud._body.get_child(0) as Label).text, "the first answer tells about the UPPER")
	_key(KEY_ESCAPE)
	await _wait(3)
	_check(not paused and _game.hud.page.is_empty(), "Escape leaves the conversation")
	_key(KEY_E)
	await _wait(3)
	_key(KEY_E)
	await _wait(4)
	_check(_journey.travelling, "a returning visitor can travel with the first answer")
	_key(KEY_ESCAPE)
	await _arrival()
	_check(_journey.at_school and not paused and _game.hud.page.is_empty(),
		"the rift opens on Dawn Isle and hands back control")
	await _step(MoveCommand.new(), 20)
	_check(_runner.is_on_floor() and ValleyGround.isle_at(Vector2(_runner.global_position.x, _runner.global_position.z)).id == "dawn", "the runner lands on Dawn Isle")
	_check(_game.hud._lessons.visible and _game.hud._place.text == "Dawn Isle", "the HUD shows the island and the first lesson")
	_check(_journey.guide.global_position.distance_to(_runner.global_position) < 8.0, "Tharser waits at the arrival point")

func _test_lessons() -> void:
	var progress := _game.progress
	for i in TutorialJourney.STEPS.size():
		var spot: Vector2 = TutorialJourney.STEPS[i]
		await _place(ExpansionLayout.school(spot, 1.9))
		await _step(MoveCommand.new(), 30)
		if i == 4:
			_check(not progress.lessons.has("steps"), "five steps are not enough")
	_check(progress.lessons.has("steps"), "touching all six steps completes the first lesson")

	await _place(ExpansionLayout.school(Vector2(-7.09, -6.4), 0.1))
	await _step(_input(Vector3.FORWARD), 60)
	_check(progress.lessons.has("vault"), "running at a low rail completes the vault lesson")

	await _place(ExpansionLayout.school(Vector2(-2.8, -8.65), 0.1))
	await _step(_input(Vector3.FORWARD, true), 29)
	var slide := _input(Vector3.FORWARD, true)
	slide.slide = true
	await _step(slide, 1)
	await _step(_input(Vector3.FORWARD), 48)
	_check(progress.lessons.has("slide"), "sliding below the gate completes the slide lesson")

	await _place(ExpansionLayout.school(Vector2(-2.8, -22.4), 0.1))
	var crouch := MoveCommand.new()
	crouch.toggle_crouch = true
	await _step(crouch, 1)
	await _step(_input(Vector3.FORWARD), 110)
	_check(progress.lessons.has("crouch"), "walking crouched below the gate completes the crouch lesson")
	await _step(crouch, 1)

	await _place(ExpansionLayout.school(Vector2(-19.12, -19.2), 1.6))
	await _step(MoveCommand.new(), 15)
	_check(not progress.tutorial_done(), "four lessons leave the training open")
	for i in 90:
		var at := _runner.global_position.z - ValleyGround.DAWN_ORIGIN.z
		await _step(_input(Vector3.FORWARD, true, at < -24.0 and at > -24.8), 1)
	_check(progress.lessons.has("gap") and progress.tutorial_done(), "jumping the boardwalk gap completes the training")
	_check(not _game.hud._lessons.visible and progress.attribute("mastery").xp > 0, "the finished training pays out Mastery and clears the tracker")

func _test_return() -> void:
	# The villagers walk around by chance, and Marcus may stand nearer than Tharser.
	for resident in _game.valley.residents:
		resident.target.enabled = false
	_game.challenges.start(_game.challenges.lookup("precision"))
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and "Five lessons" in (_game.hud._body.get_child(0) as Label).text, "Tharser congratulates a trained runner")
	_check(_game.hud._body.find_children("*", "Button", true, false).any(func(button: Button) -> bool: return button.text == "Then teach me magic"), "and tells that moving is not enough")
	# What comes of that has its own test, see update_14_test.
	_game.progress.chronicle.tell("sent")
	_key(KEY_ESCAPE)
	await _wait(3)
	_key(KEY_E)
	await _wait(3)
	_key(KEY_E)
	await _arrival()
	await _step(MoveCommand.new(), 20)
	_check(not _journey.at_school and _runner.global_position.distance_to(_game.valley.spawn_point.global_position) < 1.0 and _runner.is_on_floor(),
		"the rift returns the runner to Willow Run")
	_check(_game.challenges.active == null, "travelling ends a running trial")
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)
	_check("violet rift" in (_game.hud._body.get_child(0) as Label).text, "his words change after the tutorial")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_saves() -> void:
	var path := "user://islands-test-%d.json" % Time.get_ticks_usec()
	_game.progress._path = path
	_game.progress._schedule_save()
	_check(_game.progress.save_now(), "tutorial progress saves")
	var probe := ParkourProgress.new()
	_game.add_child(probe)
	probe.configure(_runner, path)
	_check(probe.tutorial_done() and probe.met_guide, "reloading keeps the finished tutorial")
	probe._apply_state({"version": 1, "lessons": ["steps", "unknown", 4]})
	_check(probe.lessons.size() == 1, "unknown lessons in a save are ignored")
	probe._apply_state({"version": 1, "best_combo": 120})
	_check(probe.lessons.is_empty() and probe.best_combo == 120, "saves from before the islands still load")
	probe.queue_free()
	for file in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_game.progress._path = ""

func _beside_guide() -> Vector3:
	var at := _journey.guide.global_position
	var toward := (_runner.spawn - at) * Vector3(1, 0, 1)
	var spot := at + toward.normalized() * 1.6
	return ExpansionLayout.ground(Vector2(spot.x, spot.z), 0.1)

func _follow(route: Array) -> int:
	await _place(ExpansionLayout.ground(route[0], 0.1))
	var reached := 0
	for point: Vector2 in route:
		var arrived := false
		for i in 400:
			var toward := Vector3(point.x - _runner.global_position.x, 0, point.y - _runner.global_position.z)
			if toward.length() < 1.0:
				arrived = true
				break
			await _step(_input(toward.normalized()), 1)
		if not arrived:
			print("Stuck before ", point, " at ", _runner.global_position)
			break
		reached += 1
	return reached

func _arrival() -> void:
	for i in 80:
		await process_frame
		await physics_frame
		if not _journey.travelling:
			break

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
