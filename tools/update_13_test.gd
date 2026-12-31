extends "res://tools/update_11_test.gd"
## The Arcane VFX library in the game: whether all of it works, whether every
## moment shows what belongs to it, and whether everything is put away again.

const Library := preload("res://Arcana/Registry.gd")
const LibraryEffect := preload("res://Arcana/Effect.gd")
const Daylight := preload("res://tools/arcane_daylight.gd")

var _show: ArcaneShow
var _seen: Array = []

func _run() -> void:
	_save_path = "user://update_13_test.json"
	_forget()
	_test_nobody_there()
	await _begin_game()
	_astral = _game.astral
	_show = _game.show
	_show.started.connect(func(look: String, _at: Vector3) -> void: _seen.append(look))
	await _test_library()
	_test_daylight()
	await _test_looks()
	await _test_pool()
	await _test_quality()
	await _test_doors()
	await _test_moves()
	await _test_loose_stone()
	await _test_growth()
	await _test_fire()
	await _test_hollow()
	await _test_wings()
	await _test_travelers()
	await _test_anchor()
	await _test_circle()
	await _test_put_away()
	print("SUNSKIP 1.3 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _saw(look: String) -> int:
	return _seen.count(look)

func _test_nobody_there() -> void:
	var lonely := Node3D.new()
	ArcaneShow.play("fire_hit", Vector3.ZERO)
	_check(ArcaneShow.borrow("astral_wings", lonely) == null, "without a game nobody is bothered by the effects")
	ArcaneShow.give_back(null)
	ArcaneShow.shine(null, 2.0)
	lonely.free()

# --- The library ---

func _test_library() -> void:
	Library.init()
	var own := Library.library.keys().filter(func(id: String) -> bool: return FileAccess.file_exists("res://Arcana/Assets/%s/%s.json" % [id.get_slice(".", 0).capitalize(), id.get_slice(".", 1)]))
	_check(own.size() == 120, "all 120 effects of the library are here (%d)" % own.size())
	var broken := []
	var holder := Node3D.new()
	root.add_child(holder)
	for id: String in own:
		var effect := LibraryEffect.new()
		effect.autoplay = false
		holder.add_child(effect)
		effect.configure(id, {}, 1)
		for part: float in [0.1, 0.5, 0.9]:
			effect.seek(effect.duration() * part)
		if effect.parts.is_empty() or not effect.motion.visible:
			broken.append(id)
		effect.free()
	holder.free()
	_check(broken.is_empty(), "and every one of them can be shown %s" % str(broken))
	_check(FileAccess.get_file_as_string("res://export_presets.cfg").contains("include_filter=\"Arcana/*.json\""), "the recipes go into the exe")
	await _wait(1)

func _test_daylight() -> void:
	var same := true
	for name: String in Daylight.GLOWING:
		same = same and FileAccess.get_file_as_string(Daylight.TO + name + ".gdshader") == Daylight.by_daylight(name)
	_check(same, "the daylight shaders belong to this version of the library")

func _test_looks() -> void:
	# The warming up behind the title screen takes a moment.
	await _wait(80)
	var wrong := []
	var dim := []
	for look: String in ArcaneShow.LOOKS:
		var wish: Dictionary = ArcaneShow.LOOKS[look]
		if not Library.library.has(wish.id):
			wrong.append(look)
			continue
		var effect := ArcaneShow.borrow(look, _game)
		var kinds: Array = effect.parts.map(func(part: Dictionary) -> String: return part.style)
		for kind: String in wish.get("without", []):
			if kind in kinds or not Library.library[wish.id].components.any(func(part: Dictionary) -> bool: return part.type == kind):
				wrong.append(look + "/" + kind)
		for node in effect.find_children("*", "GeometryInstance3D", true, false):
			var finish := (node as GeometryInstance3D).material_override as ShaderMaterial
			if finish.shader.resource_path.begins_with("res://Arcana") and finish.shader.code.contains("blend_add"):
				dim.append(look)
		if wish.get("once", false) and effect.params.loop:
			wrong.append(look + "/loop")
		ArcaneShow.give_back(effect)
	_check(wrong.is_empty(), "every look is a recipe of the library, without what it leaves out %s" % str(wrong))
	_check(dim.is_empty(), "and keeps its color by day %s" % str(dim))
	var file: Dictionary = Library.read("res://Arcana/Assets/Fire/fireball.json")
	_check(Library.library["fire.fireball"].hash() == file.hash(), "the recipes themselves stay as they were")

func _test_pool() -> void:
	var here := _runner.global_position + Vector3(0, 1, -3)
	var count := _show.get_child_count()
	ArcaneShow.play("fire_hit", here)
	var effect: LibraryEffect = _show._busy.back()
	_check(effect.visible and effect.global_position.is_equal_approx(here) and _show.get_child_count() == count, "a moment is shown where it happens, out of what was ready")
	await _until_true(func() -> bool: return not effect in _show._busy, 200)
	_check(not effect.visible and effect in _show._idle["fire_hit"], "and is put away when it is over")
	var busy := _show._busy.size()
	ArcaneShow.play("fire_hit", here + Vector3(0, 0, 400))
	_check(_show._busy.size() == busy, "nobody draws what happens far away")
	for i in 8:
		ArcaneShow.play("fire_hit", here)
	_check(_show._busy.size() == busy + 8, "many at once is no problem")
	await _until_true(func() -> bool: return _show._busy.size() == busy, 200)
	var cart := Node3D.new()
	_game.add_child(cart)
	var kept := ArcaneShow.borrow("astral_wings", cart)
	cart.global_position = Vector3(3, 4, 5)
	_check(kept.global_position.is_equal_approx(Vector3(3, 4, 5)), "something borrowed moves along")
	await _wait(400)
	_check(kept.visible and kept.playing, "and stays as long as it is needed")
	ArcaneShow.give_back(kept)
	ArcaneShow.give_back(kept)
	_check(_show._idle["astral_wings"].count(kept) == 1 and kept.get_parent() == _show, "it is brought back once")
	var lost := ArcaneShow.borrow("astral_wings", cart)
	cart.free()
	_show.set_tier(1)
	_show.set_tier(2)
	_check(not is_instance_valid(lost) and ArcaneShow.borrow("astral_wings", _game) != null, "and somebody who leaves with it does no harm")
	ArcaneShow.give_back(_show._busy.back())
	var flat := ArcaneShow.basis_along(Vector3.UP)
	_check(is_equal_approx(flat.determinant(), 1.0) and flat.x.is_equal_approx(Vector3.UP), "also straight up it knows its way")

func _test_quality() -> void:
	var breach: LibraryEffect = _road.outer._breach
	_check(breach != null and breach.quality == 2, "a high picture gets rich effects")
	var before: int = breach.particles
	_game.quality._show(PictureQuality.LOW)
	_check(_show.tier == 0 and breach.quality == 0 and breach.particles < before and breach.playing, "a low picture gets lighter ones, right away")
	var other := ArcaneShow.borrow("fire_flight", _game)
	_check(other.quality == 0, "also those that were waiting")
	ArcaneShow.give_back(other)
	_game.quality._show(PictureQuality.HIGH)
	_check(breach.quality == 2, "and back again")
	await _wait(2)

# --- Where they are used ---

func _test_doors() -> void:
	_magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": 1, "xp": 0, "unlocked": ["fireball"]})
	await _wait(3)
	var door := _road.outer
	_check(door.opened and door._breach.is_visible_in_tree() and not door._sheet.visible and is_equal_approx(door._breach.scale.x, VioletRift.FILL), "the violet rift is the one of the library")
	door.close()
	_check(door._breach.scale.x < 0.01, "it closes")
	door.unfold()
	await _wait(200)
	_check(_saw("rift_opening") == 1 and absf(door._breach.scale.x - VioletRift.FILL) < 0.05, "and tears open")
	var crack: SkyRift = _game.journey._rift
	_check(crack._breach.is_visible_in_tree() and crack._breach.asset_id == "rifts.fracture" and Color(str(crack._breach.params.primary)).b > 0.9, "Tharser's crack in time is the fracture, in his blue")
	crack.set_width(0.0, 0.0)
	_check(not crack._breach.visible, "gone when he moves on")
	crack.set_width(1.0, 0.0)
	_check(crack._breach.visible, "and there again")

func _test_moves() -> void:
	_progress.set_developer_mode(true)
	await _place(ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1))
	await _step(MoveCommand.new(), 30)
	_seen.clear()
	var command := MoveCommand.new()
	command.direction = Vector3.FORWARD
	command.dash = true
	await _step(command, 1)
	command.dash = false
	await _step(command, 40)
	_check(_saw("wind_dash") == 1, "a dash leaves a little wind behind")
	command.jump = true
	await _step(command, 1)
	command.jump = false
	await _step(command, 12)
	_check(_saw("wind_jump") == 1, "so does a jump")
	command.jump = true
	await _step(command, 1)
	command.jump = false
	_check(_saw("wind_jump") == 2, "and a second one in the air")
	await _step(MoveCommand.new(), 90)
	_check(_saw("crumbs") == 1, "crumbs jump up where the runner lands")
	var bits := _show.find_children("*", "Crumbs", false, false) as Array
	var soft: int = (bits[0] as Crumbs).amount if not bits.is_empty() else 99
	_runner.landed.emit(16.0)
	var hard := _show.find_children("*", "Crumbs", false, false).map(func(node: Node) -> int: return (node as Crumbs).amount)
	_check(hard.max() > soft and hard.max() <= Crumbs.MOST, "more of them after a long fall (%d and %d)" % [soft, hard.max()])
	await _step(MoveCommand.new(), 120)
	for i in 9:
		ArcaneMoves.air_jump(_runner.global_position)
		ArcaneMoves.landing(_runner.global_position, 8.0)
	await _step(MoveCommand.new(), 120)
	_check(WindWisp._waiting.size() <= WindWisp.READY and Crumbs._waiting.size() <= Crumbs.READY and _show.find_children("*", "WindWisp", false, false).size() <= WindWisp.READY, "what blew over is cleaned up")
	_progress.set_developer_mode(false)

## A stone that carries somebody: no running on the spot, and its moss stays on it.
func _test_loose_stone() -> void:
	var at := _runner.global_position + Vector3(0.0, 9.0, 0.0)
	var stone := LooseStone.new({"size": Vector3(3.0, 0.5, 3.0), "at": at, "yaw": 0.0, "swing": Vector3(3.0, 0.0, 0.0), "period": 4.0})
	_game.add_child(stone)
	await _place(at + Vector3.UP * 0.05)
	var heading := _runner.visual.rotation.y
	var clock := 0.0
	var fastest := 0.0
	var still := true
	for i in 200:
		clock += 1.0 / 60.0
		stone.move(clock, 1.0 / 60.0, true)
		await _step(MoveCommand.new(), 1)
		if i > 20:
			fastest = maxf(fastest, _runner.ground_speed)
			still = still and _runner.animation_clip() == RunnerAnimator.Clip.IDLE
	_check(_runner.is_on_floor() and absf(_runner.global_position.x - stone.global_position.x) < 0.4, "a moving stone carries the runner along (%.2f m off)" % absf(_runner.global_position.x - stone.global_position.x))
	_check(still and fastest < 0.2, "and the feet stand still on it (%.2f m/s)" % fastest)
	_check(absf(angle_difference(heading, _runner.visual.rotation.y)) < 0.05, "and nobody turns along with it")
	var command := MoveCommand.new()
	command.direction = Vector3(0, 0, -1)
	var fast := 0.0
	for i in 12:
		clock += 1.0 / 60.0
		stone.move(clock, 1.0 / 60.0, true)
		await _step(command, 1)
		fast = maxf(fast, _runner.ground_speed)
	_check(fast > 1.5 and _runner.animation_clip() != RunnerAnimator.Clip.IDLE, "but walking on it is walking (%.2f m/s)" % fast)
	stone.free()
	var made := DriftMasonry.new(MissionPlan.make(4, 77))._loose(_game, {"kind": "drifter", "size": Vector3(2, 0.5, 2), "at": at, "yaw": 0.3, "swing": Vector3(2, 0, 0)})
	var finish: ShaderMaterial = null
	for node: MeshInstance3D in made.skin.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and node.get_active_material(0) is ShaderMaterial and (node.get_active_material(0) as ShaderMaterial).get_shader_parameter("loose") == true:
			finish = node.get_active_material(0)
	_check(finish != null and finish.get_shader_parameter("origin") == made.home, "its moss belongs to the stone, not to the place where it is")
	made.free()
	await _place(ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1))

func _test_growth() -> void:
	_seen.clear()
	_game._celebrate("mark")
	_check(_saw("growth") == 1, "light opens around a mark that grows")
	_progress.magic.level_reached.emit(2)
	_check(_saw("growth") == 2, "and around Magic Mastery")

func _test_fire() -> void:
	await _until_true(func() -> bool: return not _game.hud.announcing(), 1500)
	_defense.invade()
	await _step(MoveCommand.new(), 10)
	_game.journey.travel(TutorialJourney.WELL)
	_check(_saw("rift_departure") == 1, "who travels with Tharser leaves a figure of light")
	await _step(MoveCommand.new(), 120)
	_check(_saw("rift_arrival") == 1, "and comes out of one")
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	await _place(spot + Vector3(-8.0, 0.1, 0.0))
	_game.camera.face(Vector3.RIGHT)
	await _step(MoveCommand.new(), 30)
	_at_level(4)
	_caster.turn(true)
	for case: Array in [[4, "fire_flight", "", 0], [5, "fire_flight", "", 0], [10, "fire_flight_wide", "astral", 1]]:
		_at_level(case[0])
		_caster.turn(true)
		if case[2] == "astral":
			_astral.take()
		_wave()
		_seen.clear()
		_caster.energy = 100.0
		_caster.cooldown = 0.0
		_caster.cast()
		await _step(MoveCommand.new(), 9)
		var bolt := _caster._flying[0] as Fireball
		var flight := bolt._flight
		_check(flight != null and flight.get_meta(&"look") == case[1] and flight.get_meta(&"colors") == case[2] and not bolt._ball.visible, "level %d%s throws %s" % [case[0], " in the Astral Form" if case[2] != "" else "", case[1]])
		_check(flight.global_basis.x.normalized().dot(bolt.heading) > 0.99 and flight.global_position.distance_to(bolt.global_position) < 0.01, "it looks where it goes")
		# Straight into the ground.
		bolt.global_position = spot + Vector3(-4.0, 0.3, 0.0)
		_caster._burst(bolt, bolt.global_position)
		_check(bolt._flight == null and _saw("fire_hit") == 1 and _saw("fire_ring") == case[3], "and bursts %s" % ("with a ring of fire" if case[3] == 1 else "without one"))
		_astral.leave()
		await _step(MoveCommand.new(), 100)
	_seen.clear()
	var high := _caster._take(_caster.ability()) as Fireball
	high.area = 3.6
	high.astral = true
	high.launch(spot + Vector3(0, 9, 0), Vector3.RIGHT)
	high.finish(high.global_position, true)
	_check(_saw("fire_ring") == 0 and high._wave.visible, "high in the air there is no ground to burn")
	_caster.turn(false)

func _test_hollow() -> void:
	_quiet_down()
	_wave()
	await _step(MoveCommand.new(), 4)
	_seen.clear()
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	var foe := _join(Kind.LEECH, spot)
	await _step(MoveCommand.new(), 3)
	_defense._remove(foe, true)
	_check(_saw("hollow_hit") == 1, "one of the Hollow falls apart in violet")
	var herald := _stand_in(Kind.HERALD, spot + Vector3.UP * HollowMind.HOVER)
	herald.hits = 2
	await _step(MoveCommand.new(), 3)
	_check(_saw("hollow_coming") == 1, "a Herald comes out of the dark")
	_defense._mark_hit(herald)
	_check(_saw("hollow_hit") == 2, "shows that it was hit")
	_defense._remove(herald, true)
	_check(_saw("hollow_herald") == 1, "and tears apart in the end")
	_defense._set_crystals(1 << 1)
	_defense._set_crystals(0)
	_check(_saw("hollow_crystal") == 1, "a dark crystal shatters")
	_defense._change_stage(Stage.SAVED)
	_check(_saw("well_held") == 1, "and the Wellspring breathes out when it is saved")
	_quiet_down()
	await _step(MoveCommand.new(), 5)

func _test_wings() -> void:
	_at_level(10)
	_astral.essence = 1.0
	_seen.clear()
	_check(_astral.take() and _saw("astral_rise") == 1, "the Astral Form begins in a circle of light")
	await _fly(Vector3.ZERO, 30)
	var wings := _runner.astral._wings
	_check(wings != null and wings.visible and wings.global_position.distance_to(_runner.global_position + Vector3.UP * 1.2) < 1.0, "with wings on the back")
	var behind := wings.global_basis.z.normalized().dot(_runner.visual.global_basis.z)
	_check(behind > 0.6, "at the right side of it (%.2f)" % behind)
	_check(wings.global_basis.determinant() > 0.0 and wings.global_basis.x.normalized().dot(_runner.visual.global_basis.x) > 0.8, "and not inside out")
	_astral.leave()
	_check(_saw("astral_leave") == 1, "the body comes back out of the light")
	await _step(MoveCommand.new(), 90)
	_check(_runner.astral._wings == null and wings.get_parent() == _show, "and the wings are gone")

func _test_travelers() -> void:
	var friend := RemoteRunner.new()
	_game.add_child(friend)
	friend.set_process(false)
	await _wait(2)
	_seen.clear()
	var state := RunnerState.new()
	state.position = _runner.global_position + Vector3(2, 0, 0)
	var time := 1000.0
	for step: Array in [[RunnerAnimator.Clip.RUN, 0.0, 0], [RunnerAnimator.Clip.DASH, 0.0, 0], [RunnerAnimator.Clip.DOUBLE_JUMP, 0.0, 0], [RunnerAnimator.Clip.SOAR, 0.0, 0], [RunnerAnimator.Clip.IDLE, 0.0, 0], [RunnerAnimator.Clip.IDLE, 60.0, 1]]:
		var next := RunnerState.decode(state.encode())
		next.clip = step[0]
		next.position.x += step[1]
		next.relocations = step[2]
		next.velocity = Vector3(8, 0, 0) if step[0] == RunnerAnimator.Clip.DASH else Vector3.ZERO
		next.time = int(time)
		friend.receive(next, time)
		for i in 12:
			friend.advance(0.016, time + 100.0 + i * 16.0)
		time += 200.0
		if step[0] == RunnerAnimator.Clip.SOAR:
			await _wait(4)
			_check(friend.astral._wings != null, "a friend in the Astral Form has wings too")
	_check(_saw("wind_dash") == 1 and _saw("wind_jump") == 1, "the moves of a friend stir the air as well")
	_check(_saw("rift_departure") == 1 and _saw("rift_arrival") == 1, "and so do their journeys")
	friend.queue_free()
	await _wait(3)

func _test_anchor() -> void:
	_seen.clear()
	var anchor := DriftAnchor.new()
	_game.add_child(anchor)
	anchor.global_position = _runner.global_position + Vector3(0, 0, -6)
	anchor.build(DriftMasonry.new(MissionPlan.make(3, 77)))
	await _wait(2)
	_check(anchor._rift._breach != null and not anchor._rift._breach.is_visible_in_tree(), "a sleeping anchor holds no rift")
	anchor.light()
	await _wait(80)
	_check(_saw("anchor_lit") == 1 and anchor._rift._breach.is_visible_in_tree(), "one that is lit unlocks and opens")
	anchor.free()
	await _wait(2)

func _test_circle() -> void:
	_magic.restore({"rift_open": true, "arrived": true, "met": true})
	_game.journey.place = BeyondLayout.ID
	_game._enter_island(BeyondLayout.ID)
	await _place(BeyondLayout.at(Vector2(0, 5)) + Vector3.UP * 0.2)
	_seen.clear()
	_road.awaken()
	await _until_true(func() -> bool: return _road.clock > 5.0, 600)
	_check(_road._figure != null and _road._figure.visible, "a circle draws itself around whoever awakens")
	await _until_true(func() -> bool: return _road._burst, 600)
	_check(_saw("astral_rise") == 1, "and the light breaks out")
	_road.skip()
	await _wait(5)
	_check(_road._figure == null and not _road.staging(), "nothing of it stays after the scene")

func _test_put_away() -> void:
	await _wait(400)
	var left: Array = _show._busy.filter(func(effect: Variant) -> bool: return is_instance_valid(effect)).map(func(effect: LibraryEffect) -> String: return effect.get_meta(&"look"))
	left.sort()
	_check(left == ["rift_beyond", "rift_beyond", "rift_tharser"], "in the end only the standing rifts are left %s" % str(left))
