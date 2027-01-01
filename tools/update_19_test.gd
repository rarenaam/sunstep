extends SceneTree
## 1.9: the water of the islands. Wading, swimming, diving and getting out again.

var _game: SunskipGame
var _runner: SunskipRunner
var _checks := 0
var _failures := 0
var _landings := 0
var _effects := {}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_game = load("res://scenes/main.tscn").instantiate()
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_runner.automatic_simulation = false
	_runner.landed.connect(func(_impact: float) -> void: _landings += 1)
	_game.show.started.connect(func(look: String, _at: Vector3) -> void: _effects[look] = _effects.get(look, 0) + 1)
	await _frames(12)
	_test_map()
	await _test_wading()
	await _test_swimming()
	await _test_diving()
	await _test_fall()
	await _test_way_out()
	await _test_stones()
	await _test_banks()
	await _test_edge()
	await _test_rest()
	print("UPDATE 1.9 QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	_game.queue_free()
	for i in 12:
		await process_frame
	quit(0 if _failures == 0 else 1)

func _test_map() -> void:
	var z := 8.0
	var middle := Vector2(ValleyGround.river_center(z), z)
	_check(WaterMap.level(middle) == ValleyGround.BROOK_LEVEL, "the brook stands at its level")
	_check(WaterMap.level(ValleyGround.PLAZA) == WaterMap.NONE, "there is no water on the plaza")
	_check(WaterMap.level(Vector2(16.6, -43.6)) == ValleyGround.TARN_LEVEL, "the tarn has its own level")
	_check(WaterMap.level(CenterLayout.CENTER) == WaterMap.NONE, "The Center is dry")
	_check(WaterMap.depth(Vector3(middle.x, -12.0, middle.y)) == 0.0, "nobody swims in the rock below the brook")
	_check(WaterMap.column(middle) > 2.3, "the brook is deep enough to dive (%.2f m)" % WaterMap.column(middle))
	var pool := Vector2(ValleyGround.river_center(-30.5), -30.5)
	_check(WaterMap.column(pool) > 3.2, "the pool below the waterfall is deeper (%.2f m)" % WaterMap.column(pool))
	_check(WaterMap.column(Vector2(16.6, -43.6)) > 2.0, "so is the tarn (%.2f m)" % WaterMap.column(Vector2(16.6, -43.6)))
	for i in 8:
		var stone := ExpansionLayout.stream_step(i)
		_check(stone.y > WaterMap.level(Vector2(stone.x, stone.z)) + 0.3, "stepping stone %d is dry" % i)

func _test_wading() -> void:
	_runner.place_at(ExpansionLayout.ground(Vector2(-6.0, 10.1), 0.1), 0.0)
	await _drive(Vector3.LEFT, 40)
	var dry := _runner.ground_speed
	var z := 14.0
	var x := ValleyGround.river_center(z) - ValleyGround.river_width(z)
	while WaterMap.column(Vector2(x, z)) < 0.95:
		x += 0.05
	_runner.place_at(Vector3(x, ValleyGround.height(x, z) + 0.05, z), 0.0)
	await _drive(Vector3.FORWARD, 40)
	_check(_runner.mode == RunnerMotor.Mode.GROUND, "in water up to the waist you still walk")
	_check(_runner.ground_speed < dry * 0.68 and _runner.ground_speed > dry * 0.35, "and that is slower (%.1f instead of %.1f m/s)" % [_runner.ground_speed, dry])
	_check(WaterRings.count() > 0, "steps make waves")
	_check(_effects.get("splash", 0) > 0, "and splashes")

func _test_swimming() -> void:
	var z := 14.0
	var from := ValleyGround.river_center(z) - ValleyGround.river_width(z) - 1.0
	_runner.place_at(ExpansionLayout.ground(Vector2(from, z), 0.05), 0.0)
	for i in 200:
		await _drive(Vector3.RIGHT, 1)
		if _runner.mode == RunnerMotor.Mode.SWIM:
			break
	await _drive(Vector3.RIGHT, 20)
	_check(_runner.mode == RunnerMotor.Mode.SWIM, "walking on into the brook ends in swimming")
	await _drive(Vector3.ZERO, 120)
	_check(absf(_runner.submerged - _runner.tuning.float_depth) < 0.08, "somebody who does nothing floats (%.2f m)" % _runner.submerged)
	_check(_runner.animation_clip() == RunnerAnimator.Clip.SWIM, "and looks like it")
	_afloat(z + 12.0)
	await _drive(Vector3.FORWARD, 90)
	var calm := _runner.ground_speed
	_check(calm > 3.0 and calm < 4.2, "swimming goes at %.1f m/s" % calm)
	_check(_runner.visual.strokes > 1, "with strokes of the arms")
	var breath := _runner.stamina.ratio()
	await _drive(Vector3.FORWARD, 60, {"sprint": true})
	_check(_runner.ground_speed > calm + 1.0, "Shift swims faster (%.1f m/s)" % _runner.ground_speed)
	_check(_runner.stamina.ratio() < breath, "and costs stamina")
	_check(_game.camera.view.global_position.y > ValleyGround.BROOK_LEVEL, "the camera stays above the water")
	_game.blade.take("longsword" if Armory.about("longsword") != null else CenterDesk.FIRST)
	_game.blade.drawn = true
	_game.blade.swing()
	_check(not _game.blade.busy(), "nobody swings a sword while they swim")
	_game.blade.drawn = false

func _test_diving() -> void:
	_afloat(6.0)
	await _drive(Vector3.ZERO, 30)
	await _drive(Vector3.ZERO, 70, {"holding_slide": true})
	_check(_runner.submerged > 2.1, "Ctrl dives (%.2f m)" % _runner.submerged)
	await _frames(20)
	_check(_game.camera.view.global_position.y < ValleyGround.BROOK_LEVEL, "the camera comes along")
	_game.underwater.look(_game.camera.view.global_position)
	_check(_game.underwater.inside and _game.underwater.visible, "and the picture turns blue")
	_check(_runner.stance.current_height() < 1.0, "a diver lies flat")
	var deep := _runner.submerged
	await _drive(Vector3.ZERO, 40, {"holding_jump": true})
	_check(_runner.submerged < deep - 0.5, "Space comes up")
	await _drive(Vector3.ZERO, 30, {"holding_slide": true})
	await _drive(Vector3.ZERO, 300)
	_check(absf(_runner.submerged - _runner.tuning.float_depth) < 0.1, "somebody who lets go comes up by themselves")
	_check(_runner.stance.kind == RunnerStance.Kind.STAND, "and stands up straight again")
	await _frames(20)
	_game.underwater.look(_game.camera.view.global_position)
	_check(not _game.underwater.inside, "above the water nothing is blue")

func _test_fall() -> void:
	var z := 6.0
	_landings = 0
	_effects.clear()
	_runner.place_at(Vector3(ValleyGround.river_center(z), 9.0, z), 0.0)
	await _drive(Vector3.ZERO, 150)
	_check(_landings == 0 and _runner.mode == RunnerMotor.Mode.SWIM, "deep water breaks a fall")
	_check(_effects.get("splash", 0) >= 1 and _effects.get("crumbs", 0) == 0, "with a splash and without crumbs")

func _test_way_out() -> void:
	# Everywhere along the brook and on both sides a swimmer reaches dry land.
	for z: float in [-30.0, -26.0, -14.0, 2.0, 12.0, 24.0, 34.0]:
		for side: float in [-1.0, 1.0]:
			_afloat(z)
			var out := false
			for i in 420:
				_runner.simulate(_command(Vector3(side, 0.0, 0.0), {}), 1.0 / 60.0)
				await physics_frame
				if _runner.submerged <= 0.0 and _runner.is_on_floor():
					out = true
					break
			_check(out and _runner.mode == RunnerMotor.Mode.GROUND, "out of the brook at z %.0f to the %s (%.1f m from its middle)" % [z, "west" if side < 0.0 else "east", absf(_runner.global_position.x - ValleyGround.river_center(z))])
	_runner.place_at(Vector3(16.6, ValleyGround.TARN_LEVEL - 1.4, -43.6), 0.0)
	await _drive(Vector3.ZERO, 20)
	_check(_runner.mode == RunnerMotor.Mode.SWIM, "you can swim in the tarn")
	await _drive(Vector3.RIGHT, 240)
	_check(_runner.submerged <= 0.0, "and get out of it")

func _test_stones() -> void:
	var stone := ExpansionLayout.stream_step(4)
	_runner.place_at(Vector3(stone.x, ValleyGround.BROOK_LEVEL - 1.42, stone.z + 2.2), 0.0)
	await _drive(Vector3.ZERO, 10)
	await _drive(Vector3.FORWARD, 30)
	_check(_runner.global_position.z > stone.z + 0.8, "a stone in the brook stands on the bed and stops a swimmer")
	await _drive(Vector3.FORWARD, 1, {"jump": true})
	for i in 90:
		await _drive(Vector3.FORWARD if _runner.global_position.z > stone.z else Vector3.ZERO, 1, {"jump": i == 14})
	_check(_runner.is_on_floor() and absf(_runner.global_position.y - stone.y) < 0.2, "Space climbs onto it out of the water")

func _test_banks() -> void:
	_game.camera._wanted_pitch = deg_to_rad(24.0)
	var z := 14.0
	var x := ValleyGround.river_center(z) - 3.4
	_runner.place_at(Vector3(x, ValleyGround.height(x, z) + 0.05, z), 0.0)
	var lowest := INF
	for i in 12:
		_game.camera._wanted_yaw = i * TAU / 12.0
		await _drive(Vector3.ZERO, 14)
		var eye := _game.camera.view.global_position
		if WaterMap.level(Vector2(eye.x, eye.z)) > WaterMap.NONE:
			lowest = minf(lowest, eye.y - ValleyGround.BROOK_LEVEL)
	_check(lowest > 0.05, "the camera never looks under the water from the side (%.2f m above it)" % lowest)
	_game.camera._wanted_pitch = deg_to_rad(-12.0)

func _test_edge() -> void:
	# The brook runs over the rim, and so does whoever lets it.
	var rescued := [false]
	var watch := func() -> void: rescued[0] = true
	_runner.recovered.connect(watch)
	_runner.place_at(ExpansionLayout.ground(ValleyGround.PLAZA, 0.1), 0.0)
	await _drive(Vector3.ZERO, 30)
	var z := 30.0
	while ValleyGround.edge_margin(Vector2(ValleyGround.river_center(z), z)) > 3.0:
		z += 0.25
	_runner.global_position = Vector3(ValleyGround.river_center(z), ValleyGround.BROOK_LEVEL - 1.0, z)
	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	for i in 60:
		_runner.velocity = Vector3(0.0, 0.0, 4.0)
		await physics_frame
	for i in 400:
		await physics_frame
		if rescued[0]:
			break
	_runner.recovered.disconnect(watch)
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true
	await _frames(40)
	_check(rescued[0], "whoever swims over the waterfall is caught")
	_check(WaterMap.depth(_runner.global_position) == 0.0, "and comes back on dry land")

func _test_rest() -> void:
	_afloat(6.0)
	await _drive(Vector3.ZERO, 30)
	_runner.place_at(ExpansionLayout.ground(ValleyGround.PLAZA, 0.1), 0.0)
	await _drive(Vector3.FORWARD, 30)
	_check(_runner.mode == RunnerMotor.Mode.GROUND and _runner.floor_snap_length > 0.1, "out of the water everything is as it was")
	var state := RunnerState.new()
	state.clip = RunnerAnimator.Clip.SWIM
	state.fraction = 1.0
	state.wall_side = -0.5
	var heard := RunnerState.decode(state.encode())
	_check(heard != null and heard.clip == RunnerAnimator.Clip.SWIM and heard.fraction > 0.99 and absf(heard.wall_side + 0.5) < 0.02, "friends see you swim")
	for i in 40:
		WaterRings.add(Vector3.ZERO, 0.5)
	_check(WaterRings.count() == WaterRings.MOST, "there are never too many waves")
	_game.quality.choose(PictureQuality.LOW, PictureQuality.LOW)
	var sheet := _game.valley.brook.get_node("Brook sheet") as MeshInstance3D
	_check((sheet.mesh.surface_get_material(0) as ShaderMaterial).shader == ValleyBrook.PLAIN, "Low draws simple water")
	_game.quality.choose(PictureQuality.HIGH, PictureQuality.HIGH)
	_check((sheet.mesh.surface_get_material(0) as ShaderMaterial).shader == ValleyBrook.WATER, "High looks through it")

func _afloat(z: float) -> void:
	_runner.place_at(Vector3(ValleyGround.river_center(z), ValleyGround.BROOK_LEVEL - 1.42, z), 0.0)

func _command(way: Vector3, extra: Dictionary) -> MoveCommand:
	var command := MoveCommand.new()
	command.direction = way
	for key: String in extra:
		command.set(key, extra[key])
	return command

func _drive(way: Vector3, frames: int, extra := {}) -> void:
	for i in frames:
		_runner.simulate(_command(way, extra), 1.0 / 60.0)
		await physics_frame

func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
	print(("PASS  " if good else "FAIL  ") + what)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
