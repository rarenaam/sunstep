extends SceneTree

const SCENE := preload("res://scenes/main.tscn")
const KEYS := {
	"move_forward": KEY_W, "move_left": KEY_A, "move_back": KEY_S, "move_right": KEY_D,
	"jump": KEY_SPACE, "sprint": KEY_SHIFT, "slide": KEY_CTRL, "crouch": KEY_C,
	"interact": KEY_E, "pause_game": KEY_ESCAPE, "precision_walk": KEY_ALT
}

var _game: SunskipGame
var _runner: SunskipRunner
var _failures := 0
var _checks := 0
var _jumps := 0
var _landings := 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = SCENE.instantiate()
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_runner.jumped.connect(func() -> void: _jumps += 1)
	_runner.landed.connect(func(_impact: float) -> void: _landings += 1)
	await _frames(18)

	_check(_runner.is_on_floor(), "runner settles on the central spawn")
	_check(_runner.global_position.distance_to(_runner.spawn) < 0.20, "spawn lands within its intended clearing")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.IDLE, "idle pose")
	_check(_runner.visual.skeleton != null and _runner.visual._bones.count(-1) == 0,
		"all player joints bind to the imported skeleton")
	var outfit := _runner.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check((outfit.mesh.surface_get_material(0) as BaseMaterial3D).vertex_color_use_as_albedo,
		"character colors are visible")
	for resident in _game.valley.residents:
		_check(resident.model.skeleton != null and resident.model._bones.count(-1) == 0,
			"%s has a bound animated rig" % resident.name)
	for action: String in KEYS:
		var bindings := InputMap.action_get_events(action)
		_check(not bindings.is_empty() and bindings[0].physical_keycode == KEYS[action], "%s physical binding" % action)

	await _input_and_move()
	await _jump_and_stance()
	await _sprint()
	await _practice_course()
	await _world()
	await _interface()

	print("SUNSKIP QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	_game.queue_free()
	await _process_frames(24)
	quit(0 if _failures == 0 else 1)

func _input_and_move() -> void:
	_runner.respawn()
	await _frames(10)
	var axes := {KEY_W: Vector3.FORWARD, KEY_A: Vector3.LEFT, KEY_S: Vector3.BACK, KEY_D: Vector3.RIGHT}
	for key: Key in axes:
		var before := _runner.global_position
		var expected: Vector3 = axes[key].rotated(Vector3.UP, _game.camera.yaw)
		_key(key, true)
		await _frames(22)
		_key(key, false)
		_check((_runner.global_position - before).dot(expected) > 0.85, "%s moves relative to orbit" % OS.get_keycode_string(key))
		await _frames(16)
		_runner.respawn()
		await _frames(9)
	_check(_runner.ground_speed < 0.15, "braking settles after releasing the movement input")
	var initial_yaw := _game.camera.yaw
	_game.camera.orbit(Vector2(190.0, -2000.0))
	await _frames(23)
	_check(absf(angle_difference(initial_yaw,_game.camera.yaw)) > 0.30,
		"camera yaw follows orbit input")
	_check(_game.camera.pitch <= deg_to_rad(_game.camera.max_pitch + 0.02), "vertical orbit clamps")
	_game.camera.orbit(Vector2(-190.0, 286.0))
	await _frames(27)

	_key(KEY_W, true)
	_key(KEY_ALT, true)
	await _frames(24)
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.WALK, "precision walking uses walk pose")
	_key(KEY_ALT, false)
	await _frames(14)
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.RUN, "normal movement uses run pose")
	_key(KEY_W, false)

func _jump_and_stance() -> void:
	_runner.respawn()
	await _frames(14)
	var y := _runner.global_position.y
	var initial := _jumps
	_tap(KEY_SPACE)
	await _frames(9)
	_check(_jumps == initial + 1 and _runner.global_position.y > y + 0.58, "space launches a buffered physics jump")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.JUMP, "rising jump pose")
	await _frames(20)
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.FALL, "descending fall pose")
	await _frames(14)
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.LAND and _landings > 0, "landing signal and compression pose")
	await _frames(18)

	_tap(KEY_C)
	await _frames(25)
	_check(_runner.stance.kind == RunnerStance.Kind.CROUCH, "C toggles the crouch capsule")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.CROUCH, "crouched idle pose")
	_check(_game.camera.anchor_height < _game.camera.standing_height - 0.25, "camera lowers during crouch")
	_key(KEY_D, true)
	await _frames(16)
	_check(_runner.ground_speed > 1.0 and _runner.ground_speed < 3.1, "crouch walking has reduced speed")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.CROUCH_WALK, "crouch walking pose")
	_key(KEY_D, false)
	_tap(KEY_C)
	await _frames(18)
	_check(_runner.stance.kind == RunnerStance.Kind.STAND, "second C press restores standing")

func _sprint() -> void:
	_runner.automatic_simulation = false
	var runway := BoxShape3D.new()
	runway.size = Vector3(125, 0.7, 5)
	var fixture := WorldKit.collider(_game.valley, runway, Vector3(0, 9.65, 50.0))
	_move_to(Vector3(-54.0, 10.035, 50.0))
	await _drive(Vector3.ZERO, 12)
	await _drive(Vector3.RIGHT, 25, true)
	_check(_runner.sprinting and _runner.ground_speed > 8.5, "sprint reaches its configured faster speed")
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.SPRINT, "sprint pose blends in")
	_check(_game.camera.view.fov > _game.camera.neutral_fov + 1.5, "sprint increases camera FOV")
	_check(_runner.stamina.ratio() < 0.97, "sprint consumes stamina")
	await _drive(Vector3.RIGHT, 315, true)
	_check(_runner.stamina.exhausted and not _runner.sprinting, "empty stamina blocks continued sprint")
	await _drive(Vector3.ZERO, 170)
	_check(_runner.stamina.ratio() > 0.46 and not _runner.stamina.exhausted, "release and recovery unlock sprint again")
	fixture.queue_free()

func _practice_course() -> void:
	_move_to(_school(-2.8, 0.29, -8.65))
	await _drive(Vector3.ZERO, 10)
	var slow := MoveCommand.new()
	slow.slide = true
	await _step(slow)
	_check(_runner.mode != RunnerMotor.Mode.SLIDE, "Ctrl cannot slide from rest")
	await _drive(Vector3.FORWARD, 29, true)
	var slide := MoveCommand.new()
	slide.direction = Vector3.FORWARD
	slide.slide = true
	await _step(slide)
	_check(_runner.mode == RunnerMotor.Mode.SLIDE, "moving slide enters dedicated state")
	await _drive(Vector3.FORWARD, 2)
	_check(_runner.stance.current_height() < 0.9 and _runner.visual.active_clip == RunnerAnimator.Clip.SLIDE,
		"slide lowers capsule and uses slide pose")
	var pre_gate := _school_z()
	await _drive(Vector3.FORWARD, 48)
	_check(pre_gate > -13.1 and _school_z() < -15.85, "momentum carries the runner through the low gate")
	_check(_runner.stance.kind == RunnerStance.Kind.STAND, "standing restores after clearing the gate")

	_move_to(_school(-2.8, 0.28, -12.40))
	await _drive(Vector3.ZERO, 8)
	await _drive(Vector3.FORWARD, 41)
	_check(_school_z() > -13.12, "standing runner collides with the low rail")
	_move_to(_school(-2.8, 0.28, -24.6), RunnerStance.Kind.CROUCH)
	_runner.stance.requested_crouch = true
	await _drive(Vector3.ZERO, 7)
	var uncrouch := MoveCommand.new()
	uncrouch.toggle_crouch = true
	await _step(uncrouch)
	_check(_runner.stance.kind == RunnerStance.Kind.CROUCH, "clearance prevents standing under the crouch gate")
	await _drive(Vector3.BACK, 40)
	_check(_runner.stance.kind == RunnerStance.Kind.STAND, "standing automatically resumes past the headroom obstruction")

	_move_to(_school(-10.2, 0.24 + 0.46 + 0.11, -4.7))
	await _drive(Vector3.ZERO, 16)
	var jumped_before := _jumps
	var walk := MoveCommand.new()
	walk.direction = Vector3.BACK
	for i in 34:
		await _step(walk)
		if not _runner.is_on_floor():
			break
	var coyote := MoveCommand.new()
	coyote.jump = true
	await _step(coyote)
	_check(_jumps == jumped_before + 1, "coyote jump triggers just past a raised platform edge")

	_move_to(Vector3(-6.0, 0.48, 10.1))
	var buffer := MoveCommand.new()
	await _step(buffer)
	buffer.jump = true
	var buffered_before := _jumps
	await _step(buffer)
	await _drive(Vector3.ZERO, 10)
	_check(_jumps == buffered_before + 1, "jump pressed just before contact fires upon reaching floor")

func _world() -> void:
	var bridge_x := ValleyGround.river_center(ValleyGround.BRIDGE_Z)
	_move_to(Vector3(bridge_x - 8.75, 0.60, ValleyGround.BRIDGE_Z))
	await _drive(Vector3.ZERO, 14)
	await _drive(Vector3.RIGHT, 190)
	_check(_runner.global_position.x > bridge_x + 7.9 and _runner.is_on_floor(), "bridge deck is traversable across the brook")
	_move_to(_school(-19.12, 0.29, -11.2))
	await _drive(Vector3.ZERO, 10)
	await _drive(Vector3.FORWARD, 86)
	_check(_runner.global_position.y - ValleyGround.DAWN_ORIGIN.y > 1.31 and _runner.is_on_floor(), "ramp leads onto the elevated boardwalk")
	_check(ValleyGround.height(-44,-48) - ValleyGround.height(-6,10) > 5.0, "the islands have a substantial natural elevation range")

	_move_to(Vector3(-6.0, 0.34, 10.1))
	await _drive(Vector3.ZERO, 20)
	var view := _game.camera.view
	var direction := (view.global_position - _runner.global_position - Vector3.UP * 1.42).normalized()
	var block := BoxShape3D.new()
	block.size = Vector3(1.58, 2.5, 1.15)
	var blocker := WorldKit.collider(_game.valley, block, _runner.global_position + Vector3.UP * 1.4 + direction * 2.2)
	await _drive(Vector3.ZERO, 18)
	var obstructed := _game.camera.arm_length
	_check(obstructed < _game.camera.unobstructed_length - 1.0, "camera sweep shortens the boom behind an obstacle")
	blocker.queue_free()
	await _drive(Vector3.ZERO, 28)
	_check(_game.camera.arm_length > obstructed + 1.0, "camera smoothly re-extends after obstruction clears")

func _interface() -> void:
	for resident in _game.valley.residents:
		# They walk around by chance: nobody else may happen to stand nearer.
		var open: Array = []
		for other in _game.valley.residents:
			if other != resident and other.target.enabled:
				other.target.enabled = false
				open.push_back(other)
		if resident.stroll != null:
			resident.stroll.held = true
		_move_to(resident.global_position + Vector3(0,0.07,1.52))
		await _drive(Vector3.ZERO, 10)
		_check(_runner.interactions.current == resident.target and resident.badge.visible,
			"%s displays range indicator and becomes interactable" % resident.name)
		_tap(KEY_E)
		await _process_frames(3)
		var expected := "training" if resident.profile.role == "Parkour Trainer" else "dialogue"
		_check(paused and _game.hud.page == expected and _game.hud._title.text == resident.profile.speaker,
			"E opens %s interaction" % resident.name)
		_tap(KEY_ESCAPE)
		await _process_frames(3)
		_check(not paused and _game.hud.page.is_empty(), "Escape closes conversation and resumes gameplay")
		for other in open:
			other.target.enabled = true
		if resident.stroll != null:
			resident.stroll.held = false

	_tap(KEY_ESCAPE)
	await _process_frames(3)
	_check(paused and _game.hud.page == "pause", "Escape opens pause menu")
	_check(_button("Resume") != null and _button("Settings") != null and _button("Quit game") != null,
		"pause menu contains Resume, Settings, and Quit")
	_button("Settings").pressed.emit()
	await _process_frames(3)
	_check(_game.hud.page == "settings", "Settings button opens the settings screen")
	_setting("Sensitivity").get_child(1).value = 1.67
	_setting("MasterVolume").get_child(1).value = 0.43
	_setting("Motion").button_pressed = false
	await _process_frames(3)
	_check(is_equal_approx(_game.camera.sensitivity,1.67), "sensitivity slider is applied to camera")
	_check(absf(AudioServer.get_bus_volume_db(0) - linear_to_db(0.43)) < 0.05, "master volume slider updates audio bus")
	_check(not _game.camera.motion_effects, "motion toggle disables camera bob and shake")
	var arguments := OS.get_cmdline_user_args()
	if not arguments.is_empty():
		_game.preferences.file_path = arguments[0]
		_setting("Back").pressed.emit()
		var reloaded := SunskipPreferences.new()
		reloaded.file_path = arguments[0]
		reloaded.load_settings()
		_check(_game.hud.page == "pause" and is_equal_approx(reloaded.sensitivity, 1.67)
			and is_equal_approx(reloaded.master, 0.43) and not reloaded.motion, "Back saves camera and audio preferences for the next run")
	else:
		_game.hud.show_pause()
	var quit_emitted := [false]
	_game.hud.quit_pressed.disconnect(_game._quit)
	_game.hud.quit_pressed.connect(func() -> void: quit_emitted[0] = true)
	_button("Quit game").pressed.emit()
	_check(quit_emitted[0], "Quit button sends the exit request")
	_button("Resume").pressed.emit()
	await _process_frames(3)
	_check(not paused and _game.hud.page.is_empty(), "Resume button restores gameplay")

func _button(text: String) -> Button:
	for button: Button in _game.hud._body.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null

func _setting(id: String) -> Node:
	return _game.hud._body.find_child(id, true, false)

func _move_to(at: Vector3, kind := RunnerStance.Kind.STAND) -> void:
	_runner.global_position = at
	_runner.reset_motion()
	_runner.stance.apply(kind)
	_runner.reset_physics_interpolation()

func _school(x: float, y: float, z: float) -> Vector3:
	return ValleyGround.DAWN_ORIGIN + Vector3(x, y, z)

func _school_z() -> float:
	return _runner.global_position.z - ValleyGround.DAWN_ORIGIN.z

func _drive(direction: Vector3, count: int, sprint := false) -> void:
	var input := MoveCommand.new()
	input.direction = direction
	input.sprint = sprint
	for i in count:
		await _step(input)

func _step(input: MoveCommand) -> void:
	await physics_frame
	_runner.simulate(input, 1.0/60.0)
	await process_frame

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		await process_frame

func _process_frames(count: int) -> void:
	for i in count:
		await process_frame

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _tap(code: Key) -> void:
	_key(code,true)
	_key(code,false)

func _check(condition: bool, description: String) -> void:
	_checks += 1
	if condition:
		print("PASS ", description)
	else:
		_failures += 1
		printerr("FAIL ", description)
