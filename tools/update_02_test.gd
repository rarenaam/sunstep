extends SceneTree

const SCENE := preload("res://scenes/main.tscn")
const TOKEN := preload("res://scenes/sun_token.tscn")
const FLOOR_Y := 16.0
const STEP := 1.0 / 60.0

var _game: SunskipGame
var _runner: SunskipRunner
var _progress: ParkourProgress
var _fixture: Node3D
var _actions: Dictionary = {}
var _results: Array[Dictionary] = []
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
	_progress = _game.progress
	_runner.parkour_action.connect(_action)
	_game.challenges.completed.connect(func(result: Dictionary) -> void: _results.append(result))
	await _step(MoveCommand.new(),12)
	_check(_game.valley.residents.size() == 3 and _game.valley.residents[0].profile.speaker == "Marcus"
		and _game.valley.residents[1].profile.speaker == "Owen", "updated NPC profiles are active")
	_check(_game._suns.get_child_count() == ExpansionLayout.tokens().size(), "all configured collectible instances load")
	_check(not _progress.has_skill("ground_dash") and not _progress.has_skill("wall_run"), "normal profiles start with advanced skills locked")
	_check(InputMap.action_get_events("dash")[0].physical_keycode == KEY_Q, "Q is the default dash key")

	_build_fixture()
	await _test_ledge()
	await _test_advanced()
	await _test_trials()
	await _test_world_routes()
	await _test_progress()
	await _test_persistence()
	await _test_interface()

	print("SUNSKIP 0.2 QA: %d passed, %d failed (%d checks)" % [_count-_failed,_failed,_count])
	paused = false
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _build_fixture() -> void:
	_fixture = Node3D.new()
	_game.valley.add_child(_fixture)
	_collider(Vector3(0,FLOOR_Y-0.18,49),Vector3(65,.36,30))
	_collider(_at(-23,52,.35),Vector3(3.2,.70,.28))
	_collider(_at(-16,52,.35),Vector3(3.2,.70,.28))
	_collider(_at(-16,52,2.52),Vector3(3.4,.74,2.1))
	_collider(_at(-9,55,.75),Vector3(3.05,1.50,2.22))
	_collider(_at(7.0,52,2.25),Vector3(.58,4.50,12.0))
	_collider(_at(21,51,1.25),Vector3(3.40,2.50,.34))
	var ramp := WorldKit.block(_fixture,_at(-29,55,.55),Vector3(3.40,.25,7.0),Color("#8b9b83"),.03,true)
	ramp.rotation.x = deg_to_rad(13.0)

func _test_ledge() -> void:
	await _place(_at(-23,56.2))
	await _step(_input(Vector3.FORWARD),104)
	_check(_actions.get("vault",0) == 1 and _runner.global_position.z < 50.2, "basic vault clears a low rail and retains forward travel")
	await _place(_at(-16,56.2))
	await _step(_input(Vector3.FORWARD),94)
	_check(_actions.get("vault",0) == 1 and _runner.global_position.z > 52.22, "overhead sweep rejects a blocked vault")
	await _place(_at(-9,56.86))
	await _step(_input(Vector3.FORWARD,false,true),1)
	await _step(_input(Vector3.FORWARD),34)
	_check(_actions.get("mantle",0) == 1 and _runner.global_position.y > FLOOR_Y+1.40, "mantle reaches a ledge with room to stand")

func _test_advanced() -> void:
	await _place(_at(-2.0,57.5))
	await _step(_input(Vector3.FORWARD,false,false,true),10)
	_check(_actions.get("dash",0) == 0, "locked dash does not trigger")
	await _step(_input(Vector3.FORWARD,false,true),1)
	await _step(_input(Vector3.FORWARD),17)
	await _step(_input(Vector3.FORWARD,false,true),1)
	_check(_actions.get("double_jump",0) == 0, "locked second jump does not trigger")

	_progress.set_developer_mode(true)
	await _place(_at(-2.0,57.5))
	await _step(_input(Vector3.FORWARD,false,true),1)
	await _step(_input(Vector3.FORWARD),18)
	await _step(_input(Vector3.FORWARD,false,true),1)
	await _step(_input(Vector3.FORWARD),7)
	await _step(_input(Vector3.FORWARD,false,true),1)
	_check(_actions.get("double_jump",0) == 1 and _runner.aerial_move == "double_jump",
		"double jump spends one extra jump per airtime")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.DOUBLE_JUMP, "double jump selects its skeletal pose")
	await _step(_input(Vector3.FORWARD,false,false,true),1)
	_check(_runner.mode == RunnerMotor.Mode.DASH and _actions.get("dash",0) == 1, "air dash has a distinct state")
	await _step(_input(Vector3.FORWARD),17)
	await _step(_input(Vector3.FORWARD,false,false,true),1)
	_check(_actions.get("dash",0) == 1 and _runner.dash_cooldown_left > 0.0, "dash cooldown prevents an immediate repeat")

	await _place(_at(21.0,52.95))
	await _step(_input(Vector3.FORWARD,false,false,true),1)
	await _step(_input(Vector3.FORWARD),18)
	_check(_actions.get("dash",0) == 2 and _runner.global_position.z > 51.38, "ground dash cannot pass through a solid wall")

	await _place(_at(6.39,58.8))
	await _step(_input(Vector3.FORWARD,true),26)
	await _step(_input(Vector3.FORWARD,true,true),1)
	await _step(_input(Vector3.FORWARD,true),19)
	_check(_runner.mode == RunnerMotor.Mode.WALL_RUN and absf(_runner.wall_tilt) > 0.5,
		"airborne sprint starts a banked wall run beside a suitable wall")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.WALL_RUN and absf(_game.camera._bank) > 0.035,
		"wall running blends the side-on pose and camera bank")
	var wall_stamina := _runner.stamina.value
	await _step(_input(Vector3.FORWARD,true),8)
	_check(_runner.stamina.value < wall_stamina, "wall running spends stamina")
	await _step(_input(Vector3.FORWARD,true,true),1)
	var push := _runner.velocity.x
	_check(_actions.get("wall_jump",0) == 1 and push < -1.5, "wall jump pushes away from the contact surface")
	_check(_actions.get("wall_run",0) == 1, "wall run counts when its duration qualifies")
	await _step(_input(Vector3.RIGHT),10)
	await _step(_input(Vector3.RIGHT,false,true),1)
	_check(_actions.get("wall_jump",0) == 1, "wall jump cannot retrigger immediately against the same surface")

	await _place(_at(6.39,58.8))
	await _step(_input(Vector3.FORWARD,true),26)
	await _step(_input(Vector3.FORWARD,true,true),1)
	await _step(_input(Vector3.FORWARD,true),77)
	_check(_runner.mode != RunnerMotor.Mode.WALL_RUN, "wall runs stop after their time window")

	await _place(_at(25,57))
	await _step(_input(Vector3.BACK,true),26)
	var flat_slide := _input(Vector3.BACK,true)
	flat_slide.slide = true
	await _step(flat_slide,1)
	await _step(_input(Vector3.BACK,true),12)
	var flat := _runner.ground_speed
	await _place(_at(-29,52.1,1.42))
	await _step(_input(Vector3.BACK,true),26)
	await _step(flat_slide,1)
	await _step(_input(Vector3.BACK,true),12)
	_check(_runner.mode == RunnerMotor.Mode.SLIDE and _runner.ground_speed > flat + 0.18,
		"downhill sliding preserves more speed than sliding on level ground")

	await _place(_at(-3.0,58.0))
	await _step(_input(Vector3.FORWARD,true),30)
	var slide := _input(Vector3.FORWARD,true)
	slide.slide = true
	await _step(slide,1)
	await _step(_input(Vector3.FORWARD,true),13)
	await _step(_input(Vector3.FORWARD,true,true),1)
	_check(_runner.mode == RunnerMotor.Mode.AIR and _runner.velocity.y > 4.0
		and _runner.ground_speed > 5.0, "jump cancels a slide with horizontal momentum")
	await _step(MoveCommand.new(),75)
	await _place(_at(0.4,59.0,7.50))
	_progress._score_event("jump", _runner.global_position)
	_progress._score_event("slide", _runner.global_position)
	for i in 77:
		await _step(MoveCommand.new(),1)
		if _runner.is_on_floor():
			break
	await _step(MoveCommand.new(),3)
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.LAND_HARD and _progress.combo_score == 0,
		"hard impact compresses the landing pose and drops the active combo")
	_check(_progress.attribute("mastery").level == 1 and _progress.attribute("mastery").xp == 0,
		"development movement leaves lifetime experience unchanged")
	_progress.set_developer_mode(false)

func _test_world_routes() -> void:
	var targets := ExpansionLayout.tokens()
	var supported := 0
	for id: String in targets:
		var placement: Array = targets[id]
		var at: Vector3 = placement[0]
		var ray := PhysicsRayQueryParameters3D.create(at,at-Vector3.UP*2.15,1)
		var hit := _game.valley.get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			supported += 1
		else:
			print("Collection surface missing at ",id," ",at)
	_check(supported == targets.size(), "all 17 suns sit over a reachable collection surface")

	var takeoff := Vector3(ExpansionLayout.TOWER.x-0.77,ExpansionLayout.tower_y()+0.09,ExpansionLayout.TOWER.y)
	await _place(takeoff)
	await _step(_input(Vector3.RIGHT,true),19)
	await _step(_input(Vector3.RIGHT,true,true),1)
	await _step(_input(Vector3.RIGHT,true),50)
	_check(_runner.global_position.x < ExpansionLayout.HIGH_LANDING.x-0.4
		or _runner.global_position.y < ExpansionLayout.tower_y(),
		"a starter jump falls short of the Sky Gap landing")
	_progress.set_developer_mode(true)
	await _place(takeoff)
	await _step(_input(Vector3.RIGHT,true),19)
	await _step(_input(Vector3.RIGHT,true,true),1)
	await _step(_input(Vector3.RIGHT,true),30)
	await _step(_input(Vector3.RIGHT,true,true),1)
	for i in 49:
		if _runner.global_position.x >= ExpansionLayout.HIGH_LANDING.x - 0.28:
			break
		await _step(_input(Vector3.RIGHT,true),1)
	_check(_runner.global_position.x > ExpansionLayout.HIGH_LANDING.x-1.6
		and _runner.global_position.y > ExpansionLayout.tower_y()+0.26,
		"the upgraded second jump reaches the authored Sky Gap landing")
	_progress.set_developer_mode(false)
	_game.resume()

func _test_trials() -> void:
	var speed := _game.challenges.lookup("speed")
	await _place(speed.start + Vector3.UP*.1)
	_check(_runner.interactions.current != null and _runner.interactions.current.has_meta(&"trial"),
		"world beacon becomes interactable from the speed start")
	_key(KEY_E)
	for i in 4:
		await process_frame
	_check(_game.challenges.active == speed, "E starts the selected world trial")
	await _step(_input(Vector3.FORWARD),8)
	_key(KEY_R)
	for i in 4:
		await process_frame
	_check(_game.challenges.active == speed and _game.challenges.elapsed < 0.24,
		"R restarts the speed timer and route")
	await _route_drive(false,2100)
	var speed_result: Dictionary = _results.back() if not _results.is_empty() else {}
	_check(speed_result.get("id","") == "speed" and not str(speed_result.get("rating","")).is_empty(),
		"base movement completes every Stonebridge speed gate in order")
	if speed_result.has("elapsed"):
		print("TRIAL speed %.2fs %s" % [speed_result.elapsed,speed_result.rating])

	var precision := _game.challenges.lookup("precision")
	_game.challenges.start(precision)
	await _route_drive(true,2300)
	var precision_result: Dictionary = _results.back() if not _results.is_empty() else {}
	_check(precision_result.get("id","") == "precision" and precision_result.get("checkpoints",0) == 6,
		"normal jumps land on all six precision platforms")
	if precision_result.get("id","") == "precision":
		print("TRIAL precision %.2fs %s" % [precision_result.elapsed,precision_result.rating])

	var freestyle := _game.challenges.lookup("freestyle")
	_game.challenges.start(freestyle)
	await _place(ExpansionLayout.school(Vector2(-7.12,-2.25),0.05))
	await _step(_input(Vector3.FORWARD,true),32)
	await _step(_input(Vector3.FORWARD,true,true),1)
	await _step(_input(Vector3.FORWARD,true),67)
	_key(KEY_X)
	for i in 4:
		await process_frame
	var freestyle_result: Dictionary = _results.back() if not _results.is_empty() else {}
	_check(freestyle_result.get("id","") == "freestyle" and float(freestyle_result.get("value",0.0)) >= 165,
		"sprint jump and vault earn a Freestyle medal with starter abilities")
	if freestyle_result.get("id","") == "freestyle":
		print("TRIAL freestyle %d pts %s" % [roundi(freestyle_result.value),freestyle_result.rating])
	_check(not _progress.record("speed").is_empty(), "a completed trial records a personal best")
	_game.resume()

func _route_drive(precision: bool, max_frames: int) -> void:
	var last := -1
	var jumped := false
	for i in max_frames:
		var session := _game.challenges
		if session.active == null:
			return
		var point := session.active.checkpoints[session.index]
		if last != session.index:
			jumped = false
			last = session.index
		var toward := point - _runner.global_position
		toward.y = 0.0
		var direction := toward.normalized()
		if precision and toward.length() < 0.38:
			direction = Vector3.ZERO
		var approach := _runner.velocity.dot(direction)
		var jump := precision and _runner.is_on_floor() and toward.length() <= 3.26 and approach > 4.75 and not jumped
		if jump:
			jumped = true
		await _step(_input(direction,not precision,jump),1)

func _test_progress() -> void:
	var before := _progress.attribute("jump_power")
	await _place(_at(-1.0,59.0))
	for repeat in 5:
		await _step(_input(Vector3.ZERO,false,true),1)
		await _step(MoveCommand.new(),54)
	var after := _progress.attribute("jump_power")
	_check(before.level == after.level and before.xp == after.xp, "repeated jumping in place gives no Jump Power XP")
	_check(_progress.collect("qa-repeat",8) and not _progress.collect("qa-repeat",8), "a collectible id is credited only once")

	var first := _progress.finish_challenge("qa_trial",14.0,"silver")
	var replay := _progress.finish_challenge("qa_trial",17.0,"bronze")
	_check(first.best and first.xp > 0 and not replay.best and replay.xp == 0
		and _progress.record("qa_trial").rating == "silver", "slower replay cannot farm XP or overwrite a better medal")
	var balance := _progress.attribute("mastery")
	for i in 10:
		_progress.collect("qa-unlock-%d" % i,30)
	_check(_progress.attribute("mastery").level > balance.level and _progress.has_skill("ground_dash"),
		"normal Mastery progression unlocks Ground Dash")
	_check(_progress.factor("speed") >= 1.0 and _progress.factor("endurance") >= 1.0,
		"trained attributes provide movement and stamina multipliers")

	_progress.clear_combo()
	_progress._clock += 90.0
	var at := Vector3(12,0,-13)
	for i in 4:
		_progress._score_event("vault",at)
		_progress._clock += 0.54
	var repeated := _progress.combo_score
	_progress._score_event("vault",at)
	_check(repeated > 0 and _progress.combo_score == repeated, "same-move awards diminish and stop in the same area")
	_progress._score_event("slide",at)
	_check(_progress.combo_multiplier > 1.0 and _progress.last_action == "Slide",
		"combo variety increases the multiplier")
	_progress._finish_combo()
	_check(_progress.best_combo >= repeated and _progress.combo_score == 0, "banking a varied combo clears it and keeps the best score")

func _test_persistence() -> void:
	var arguments := OS.get_cmdline_user_args()
	var fixture_path := arguments[0] if not arguments.is_empty() else "user://update-02-test-%d.json" % Time.get_ticks_usec()
	var token := TOKEN.instantiate() as SunToken
	token.identifier = "qa_live_token"
	token.kind = SunToken.Kind.LOOKOUT
	token.position = _at(2.5,57.0,.8)
	token.runner = _runner
	token.progress = _progress
	_fixture.add_child(token)
	await _place(_at(2.5,57.0))
	_check(_progress.collected.has("qa_live_token"), "runner collision collects a real Lookout Sun")

	_progress._path = fixture_path
	_check(_progress.save_now(), "progress saves to an isolated profile")
	var previous_count := _progress.collected.size()
	_progress.collect("qa_second_generation",8)
	_check(_progress.save_now() and FileAccess.file_exists(fixture_path+".bak"),
		"next save commits while preserving the previous generation")
	var probe := ParkourProgress.new()
	_game.add_child(probe)
	probe.configure(_runner,fixture_path)
	_check(probe.collected.has("qa_live_token") and probe.collected.has("qa_second_generation")
		and probe.has_skill("ground_dash") and probe.record("qa_trial").rating == "silver",
		"save reload restores suns, earned skills, and personal bests")
	probe.queue_free()
	var damaged := FileAccess.open(fixture_path,FileAccess.WRITE)
	if damaged != null:
		damaged.store_string("{\"version\":9999}")
		damaged.close()
	var recovery := ParkourProgress.new()
	_game.add_child(recovery)
	recovery.configure(_runner,fixture_path)
	_check(recovery.collected.size() == previous_count and recovery.collected.has("qa_live_token")
		and not recovery.collected.has("qa_second_generation"), "invalid save recovers the last good backup")
	recovery.queue_free()

func _test_interface() -> void:
	_game.resume()
	_key(KEY_P)
	for i in 4:
		await process_frame
	_check(paused and _game.hud.page == "journal", "P opens the player statistics and progress journal")
	_key(KEY_ESCAPE)
	for i in 4:
		await process_frame
	_check(not paused and _game.hud.page.is_empty(), "Escape closes the journal and restores gameplay")
	_game.pause()
	_game.hud.developer_tools = true
	_game.hud.show_development()
	var toggle := _game.hud._body.find_child("DeveloperMode", true, false) as CheckButton
	toggle.button_pressed = true
	_check(_progress.developer_unlock and _progress.has_skill("air_dash"),
		"development menu enables temporary access to all abilities")
	toggle.button_pressed = false
	_check(not _progress.developer_unlock and _progress.has_skill("ground_dash"),
		"exiting development practice preserves earned skills")
	var count := _progress.collected.size()
	_game.hud.show_reset()
	_game.hud._body.get_child(1).pressed.emit()
	_check(_game.hud.page == "development" and _progress.collected.size() == count,
		"choosing Keep progress cancels the development reset")
	_game.hud.show_reset()
	_game.hud._body.get_child(2).pressed.emit()
	_check(_progress.collected.is_empty() and _progress.record("qa_trial").is_empty()
		and _progress.attribute("mastery").level == 1, "confirming reset clears only the disposable test profile")

func _place(point: Vector3) -> void:
	_runner.place_at(point,0.0)
	await _step(MoveCommand.new(),8)

func _input(direction: Vector3, sprint := false, jump := false, dash := false) -> MoveCommand:
	var command := MoveCommand.new()
	command.direction = direction
	command.sprint = sprint
	command.jump = jump
	command.dash = dash
	return command

func _step(command: MoveCommand, ticks: int) -> void:
	for i in ticks:
		await physics_frame
		_runner.simulate(command,STEP)
		await process_frame

func _key(code: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()

func _collider(point: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	WorldKit.collider(_fixture,shape,point)

func _at(x: float, z: float, extra := .05) -> Vector3:
	return Vector3(x,FLOOR_Y+extra,z)

func _action(id: String) -> void:
	_actions[id] = int(_actions.get(id,0))+1

func _check(condition: bool, description: String) -> void:
	_count += 1
	if condition:
		print("PASS ",description)
	else:
		_failed += 1
		printerr("FAIL ",description)
