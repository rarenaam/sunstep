extends "res://tools/update_16_test.gd"
## 1.7: the great arena at The Center. What it costs, that its floor carries
## you everywhere, that you can get to everything, and that it answers to a wave.

const ROOM := 0.45

func _run() -> void:
	_save_path = "user://update_17_test.json"
	_forget()
	await _begin_game()
	_journey = _game.journey
	_war = _game.war
	_center = _game.center
	_blade = _game.blade
	await _go_there()
	_test_cost()
	await _test_floor()
	await _test_ways()
	await _test_answers()
	print("SUNSKIP 1.7 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _down(place: Vector2, from: float) -> Dictionary:
	var top := CenterLayout.at(place, from)
	var ask := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * (from + 6.0), 1)
	return _runner.get_world_3d().direct_space_state.intersect_ray(ask)

# --- What it costs ---

func _test_cost() -> void:
	var arena: Node3D = _war.place._arena
	var pieces := 0
	var bare := []
	var casting := 0
	for shape: MeshInstance3D in arena.find_children("*", "MeshInstance3D", true, false):
		var hidden := shape.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for i in shape.mesh.get_surface_count():
			pieces += 1
			if shape.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casting += (shape.mesh as ArrayMesh).surface_get_array_index_len(i) / 3
			if not hidden and shape.get_active_material(i) == null:
				bare.append(shape.name)
	_check(pieces < 130, "the arena is drawn in few pieces (%d)" % pieces)
	_check(casting < 90000, "and what casts a shadow stays simple (%d triangles)" % casting)
	_check(bare.is_empty(), "everything has a finish %s" % [bare])
	var mover: AnimationPlayer = arena.find_children("*", "AnimationPlayer", true, false)[0]
	_check(mover.is_playing() and mover.get_animation(mover.current_animation).loop_mode == Animation.LOOP_LINEAR, "the broken worlds keep drifting")

# --- The floor ---

func _test_floor() -> void:
	await _frames(3)
	var holes := []
	var bumps := []
	for ring in range(0, 41, 2):
		var steps := maxi(1, ring * 3)
		for i in steps:
			var place := Vector2.from_angle(TAU * i / steps) * ring
			if not CenterLayout.is_free(place, ROOM) and place.length() < CenterLayout.COURT - 3.0 and place.y < CenterLayout.SOUTH - 2.0:
				continue
			var hit := _down(place, 2.6)
			if hit.is_empty():
				holes.append(place)
			elif absf(hit.position.y - CenterLayout.LIFT) > 0.35:
				bumps.append([place, snappedf(hit.position.y - CenterLayout.LIFT, 0.01)])
	_check(holes.is_empty(), "there is a floor everywhere they fight %s" % [holes.slice(0, 6)])
	_check(bumps.size() < 25, "and it is level (%d) %s" % [bumps.size(), bumps.slice(0, 8)])

# --- Getting everywhere ---

func _test_ways() -> void:
	_check(_runner.global_position.distance_to(CenterLayout.at(CenterLayout.ARRIVAL)) < 2.5 and _runner.is_on_floor(), "you arrive on your feet beside the rift")
	var lens := _runner.get_viewport().get_camera_3d().global_position
	var clear := 99.0
	for stone: MeshInstance3D in _journey.find_children("stones*", "MeshInstance3D", true, false):
		if stone.is_visible_in_tree():
			var box := stone.global_transform * stone.get_aabb()
			clear = minf(clear, box.get_center().distance_to(lens) - maxf(box.size.x, box.size.z) * 0.5)
	_check(clear > 0.3 and clear < 90.0, "and the camera is not between the stones of the rift (%.1f m)" % clear)
	var shut := []
	for i in CenterLayout.GATES.size():
		var out := CenterLayout.gate(i)
		if out.length() > CenterLayout.COURT - 2.0 or not CenterLayout.is_free(out, 0.6):
			shut.append(i)
	_check(shut.is_empty(), "nothing stands in the rifts %s" % [shut])
	var alone := []
	for ledge: Array in CenterLayout.LEDGES:
		var top: float = ledge[1] + ledge[2].y * 0.5
		var hit := _down(ledge[0], top + 1.0)
		if hit.is_empty() or absf(hit.position.y - CenterLayout.LIFT - ledge[1]) > 0.7:
			alone.append(ledge[0])
	_check(alone.is_empty(), "the ledges carry you %s" % [alone])
	await _place(CenterLayout.at(Vector2(0.0, 2.2), 0.05))
	await _frames(10)
	var target: InteractionTarget = _war.place.crystal_target
	_check(target.enabled and target.global_position.distance_to(_runner.global_position) < 3.5, "the splinter hangs within reach")
	_check(_war.place.heart().y - CenterLayout.LIFT > 12.0, "the crystal hangs high above it")

# --- What it does ---

func _test_answers() -> void:
	var place: TheCenter = _war.place
	place._surge = 1000.0
	_war.enter()
	await _frames(3)
	_check(place._surge < 20.0, "a ring of light runs over the floor when a wave comes")
	await _frames(20)
	_check(place._surge > 4.0, "and it keeps going")
	place.set_detail(0)
	var low := 0
	var all := 0
	for shape: Node3D in place._arena.find_children("*", "MeshInstance3D", true, false):
		all += 1
		low += int(shape.is_visible_in_tree())
	place.set_detail(2)
	var high := place._arena.find_children("*", "MeshInstance3D", true, false).filter(func(shape: Node3D) -> bool: return shape.is_visible_in_tree()).size()
	_check(low < high, "Low draws less of it (%d of %d)" % [low, high])
	_check(NetSession.COMMON_VERSION == "1.7.0", "only 1.7 plays with 1.7")
	_war.leave() if _war.has_method("leave") else null
