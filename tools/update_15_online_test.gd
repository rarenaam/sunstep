extends "res://tools/online_test.gd"
## 1.5 with a friend: the world goes on while somebody types a question or lives
## through that one evening. In real time, so leave out --fixed-fps.

const SAVES := preload("res://tools/update_15_test.gd")

func _run() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	_game.preferences.hints = false
	root.add_child(_game)
	current_scene = _game
	_host = _game.session
	await _frames(5)
	_game.progress._apply_state(SAVES.FOUR_CHAPTERS)
	for id: String in ["vi_lantern", "vi_birds", "vi_seam", "vi_order", "vi_count"]:
		_game.progress.chronicle.told[id] = true
	_game.guide.refresh()
	_host.host("Mila", "", HERE)
	var sam := _guest()
	sam.join("Sam", HERE)
	_check(await _until(func() -> bool: return sam.players.size() == 2 and _host.players.size() == 2, 6.0), "two of them")
	var lantern := _game.truth._on_hip.find_children("*", "MeshInstance3D", true, false)
	var before := lantern.map(func(part: MeshInstance3D) -> Mesh: return part.mesh)
	var hoodie := (_game.player.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	RunnerColors.dress(_game.player.visual, 3)
	_check(not lantern.is_empty() and not before.has(null) and lantern.map(func(part: MeshInstance3D) -> Mesh: return part.mesh) == before
		and (_game.player.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh != hoodie, "another color for the hoodie leaves the lantern as it is")
	RunnerColors.dress(_game.player.visual, 0)
	await _test_questions()
	await _test_evening(sam)
	print("SUNSKIP 1.5 ONLINE QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	for guest in _guests:
		guest.leave()
		guest.queue_free()
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _press_key(code: Key, down := true) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.unicode = 32 if code == KEY_SPACE else OS.get_keycode_string(code).to_lower().unicode_at(0)
	event.pressed = down
	Input.parse_input_event(event)

func _test_questions() -> void:
	var runner := _game.player
	var finn := _game.valley.resident("Finn")
	runner.place_at(finn.global_position + Basis(Vector3.UP, finn.rotation.y) * Vector3(0.0, 0.15, -1.4), 0.0)
	await _seconds(0.6)
	_game._open_interaction(finn.target)
	await _frames(4)
	_check(_game.hud.page == "dialogue" and not paused, "the world goes on while somebody talks")
	_game.hud.start_question()
	var at := runner.global_position
	for code: Key in [KEY_W, KEY_H, KEY_O, KEY_SPACE, KEY_A, KEY_R, KEY_E, KEY_SPACE, KEY_Y, KEY_O, KEY_U]:
		_press_key(code)
		await _seconds(0.05)
	var field: LineEdit = _game.hud._question
	_check(field.text.length() >= 9 and _game.hud.page == "dialogue", "everything somebody types ends up in the question (%s)" % field.text)
	_check(runner.global_position.distance_to(at) < 0.05 and runner.is_on_floor(), "and nobody walks or jumps because of it")
	for code: Key in [KEY_W, KEY_H, KEY_O, KEY_SPACE, KEY_A, KEY_R, KEY_E, KEY_Y, KEY_U]:
		_press_key(code, false)
	field.text_submitted.emit("who are you")
	await _frames(3)
	_check("Finn" in _all_text() and not paused, "he answers")
	_game.resume()
	await _frames(3)

func _test_evening(sam: NetSession) -> void:
	var truth := _game.truth
	var runner := _game.player
	var route: OldRoute = _game.valley.old_route
	sam._runner.place_at(route.beside(Vector3(-1.5, 0.1, 3.5)), 0.0)
	runner.place_at(route.beside(Vector3(0.2, 0.3, 2.2)), 0.0)
	await _seconds(1.0)
	_game.guide.refresh()
	var seen := _host._remotes.values()[0] as RemoteRunner
	_check(seen.visible and truth._ring.enabled, "Sam stands next to the ring")
	_game._open_interaction(truth._ring)
	_check(await _until(func() -> bool: return truth.night.active(), 14.0), "the ring remembers, also with a friend around")
	_check(_host.alone and not paused, "but everybody lives through that evening alone")
	await _seconds(0.5)
	_check(not seen.visible, "so Sam is not in it")
	_game.truth.skip()
	_check(await _until(func() -> bool: return truth.night.scene == "run", 6.0), "the runner can run")
	var line := truth.night.world.line
	await _seconds(1.5)
	_check(truth.night.world.line < line - 3.0, "with the light coming closer")
	_game.pause()
	await _frames(3)
	line = truth.night.world.line
	await _seconds(1.0)
	_check(not paused and absf(truth.night.world.line - line) < 0.1, "it waits for whoever opens the menu, although the world outside goes on")
	_game.resume()
	_check(sam.players.size() == 2 and _host.players.size() == 2, "nobody loses the connection")
	truth.leave_night()
	_check(await _until(func() -> bool: return not truth.night.active() and not _game.journey.travelling, 6.0), "X leads back to the gate")
	await _seconds(0.8)
	var mila := sam._remotes.values()[0] as RemoteRunner
	_check(not _host.alone and seen.visible and mila.position.distance_to(runner.global_position) < 0.6, "where the two of them see each other again")
