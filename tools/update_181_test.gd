extends SceneTree
## 1.8.1: what you see stops you. Rocks, fences, signs, lanterns and railings.

var _game: SunskipGame
var _runner: SunskipRunner
var _checks := 0
var _failures := 0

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
	await _frames(12)
	await _test_fence()
	await _test_rocks()
	await _test_posts()
	await _test_camera()
	print("UPDATE 1.8.1 QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	_game.queue_free()
	for i in 12:
		await process_frame
	quit(0 if _failures == 0 else 1)

func _test_fence() -> void:
	# Between two posts of the fence by the lodge, and a walk instead of a run.
	var a := Vector2(-16.5, 8.3)
	var b := Vector2(-21.4, 9.0)
	var middle := a.lerp(b, 0.5)
	var out := (b - a).normalized().orthogonal()
	for side: float in [1.0, -1.0]:
		var from := middle + out * side * 1.3
		var crossed := await _walk(from, middle - out * side * 1.3, 80)
		_check(crossed.distance_to(middle - out * side * 1.3) > 1.0, "a fence stops somebody who walks into it")
		_check((crossed - middle).dot(out) * side > 0.2, "and keeps them on their own side")

func _test_rocks() -> void:
	var bodies: Array[StaticBody3D] = []
	for child in _game.valley.vegetation.get_children():
		if child is StaticBody3D and child.collision_layer == WorldKit.SMALL:
			bodies.append(child)
	_check(bodies.size() > 100, "the rocks are solid (%d shapes)" % bodies.size())
	var tried := 0
	for body in bodies:
		var at := Vector2(body.position.x, body.position.z)
		var hull := (body.get_child(0) as CollisionShape3D).shape as ConvexPolygonShape3D
		var tall := 0.0
		for corner in hull.points:
			tall = maxf(tall, corner.y)
		if tall < 0.6 or ValleyGround.isle_at(at).id != "willow" or ValleyGround.trail_distance(at) < 2.0 or ValleyGround.river_edge(at.x, at.y) < 3.0:
			continue
		var clear := true
		for angle in 8:
			clear = clear and ValleyGround.edge_margin(at + Vector2.from_angle(angle * PI / 4.0) * 1.7) > 1.0
		if not clear:
			continue
		var from := at + Vector2(1.6, 0.0)
		var space := _runner.get_world_3d().direct_space_state
		var sight := PhysicsRayQueryParameters3D.create(ExpansionLayout.ground(from, 0.4), ExpansionLayout.ground(at, 0.4), _runner.collision_mask)
		var hit := space.intersect_ray(sight)
		_check(not hit.is_empty(), "a rock of %.2f m is in the way" % tall)
		tried += 1
		if tried >= 12:
			break
	_check(tried > 5, "%d rocks were tried" % tried)

func _test_posts() -> void:
	var sign := Vector2(4.0, -0.3)
	var stop := await _walk(sign + Vector2(0.0, 1.6), sign - Vector2(0.0, 1.6), 90)
	_check(stop.y > sign.y, "a signpost stops you")
	var lamp := Vector2(2.3, 11.6)
	stop = await _walk(lamp + Vector2(1.5, 0.0), lamp - Vector2(1.5, 0.0), 90)
	_check(stop.x > lamp.x, "so does a lantern")
	for marker: TrailMarker in _game.find_children("*", "TrailMarker", true, false):
		if marker.is_visible_in_tree():
			continue
		for body: StaticBody3D in marker.find_children("*", "StaticBody3D", true, false):
			_check(body.collision_layer == 0, "a sign that is put away is not in the way")

func _test_camera() -> void:
	_check(_game.camera.collision_mask & WorldKit.SMALL == 0, "the camera looks past small things")
	_check(_runner.collision_mask & WorldKit.SMALL != 0, "the runner does not walk through them")

func _walk(from: Vector2, to: Vector2, frames: int) -> Vector2:
	_runner.place_at(ExpansionLayout.ground(from, 0.1), 0.0)
	await _frames(4)
	var way := (to - from).normalized()
	for i in frames:
		var command := MoveCommand.new()
		command.direction = Vector3(way.x, 0.0, way.y) * 0.45
		_runner.simulate(command, 1.0 / 60.0)
		await physics_frame
	return Vector2(_runner.global_position.x, _runner.global_position.z)

func _check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_failures += 1
	print(("PASS  " if good else "FAIL  ") + what)

func _frames(count: int) -> void:
	for i in count:
		await physics_frame
