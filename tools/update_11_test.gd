extends "res://tools/update_10_test.gd"
## Mastery that changes how magic works: the wide blast of Fireball from level
## 5, and the Astral Form at level 10, alone and with friends.

var _astral: AstralForm

func _run() -> void:
	_save_path = "user://update_11_test.json"
	_forget()
	await _begin_game()
	_astral = _game.astral
	_test_numbers()
	await _test_before()
	await _test_wide_blast()
	await _test_form()
	await _test_reserve()
	await _test_not_now()
	await _test_strike()
	await _test_blue_fire()
	await _test_friends()
	await _test_pages()
	await _test_old_save()
	print("SUNSKIP 1.1 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _at_level(level: int) -> void:
	_magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": level, "xp": 0, "unlocked": ["fireball"]})

func _fly(way: Vector3, steps: int, dash := false, sprint := false) -> void:
	for i in steps:
		var command := MoveCommand.new()
		command.flight = way
		command.direction = way * Vector3(1, 0, 1)
		command.dash = dash and i == 0
		command.sprint = sprint
		await _step(command, 1)

func _test_numbers() -> void:
	var fire := _magic.rules.find("fireball")
	_check(not fire.wide_at(1) and not fire.wide_at(4) and fire.wide_at(5) and fire.wide_at(10), "Fireball gets its wide blast at level 5")
	_check(fire.area > 1.0 and fire.area_share < 1.0 and fire.area_at(12) > fire.area_at(6), "whoever stands beside it feels less, and the reach grows")
	var form := _astral.rules()
	_check(form != null and is_equal_approx(form.seconds, 5.0) and form.flight_speed > _runner.tuning.sprint_speed, "Astral Form lasts five seconds and is faster than a sprint")
	_check(_magic.rules.growth_at(5) == fire and _magic.rules.growth_at(6) == null, "the road of Mastery knows where Fireball grows")

func _test_before() -> void:
	await _place(ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1))
	await _step(MoveCommand.new(), 20)
	_check(not _astral.able() and not _astral.take() and not _game.hud.magic._form_box.visible, "without magic there is no Astral Form")
	_at_level(9)
	_check(not _astral.able(), "nor at level 9")
	_key(KEY_2)
	await _wait(2)
	_check(_runner.form == null, "and the key does nothing")

# --- Level 5 ---

func _wave() -> void:
	_quiet_down()
	_defense._clock = 0.0
	_defense.standing = 1 << 1
	_defense._due[1] = 9999.0
	_defense._change_stage(Stage.WAVE)

## One more of them, next to those who are there already.
func _join(kind: Kind, at: Vector3) -> IslandDefense.Foe:
	var foe := _defense.add(kind, at)
	foe.mood = Mood.DRINKING if kind == Kind.LEECH else Mood.CALLING
	foe.rest = 99.0
	return foe

func _circle_of_leeches(middle: Vector3) -> Array:
	var all := []
	for at: Vector3 in [Vector3.ZERO, Vector3(0.4, 0, 1.6), Vector3(0.4, 0, -1.6), Vector3(9.0, 0, 0.5)]:
		all.append(_join(Kind.LEECH, middle + at))
	return all

func _test_wide_blast() -> void:
	await _until_true(func() -> bool: return not _game.hud.announcing(), 1500)
	_defense.invade()
	await _step(MoveCommand.new(), 10)
	_game.journey.travel(TutorialJourney.WELL)
	await _step(MoveCommand.new(), 120)
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	await _place(spot + Vector3(-8.0, 0.1, 0.0))
	_game.camera.face(Vector3.RIGHT)
	await _step(MoveCommand.new(), 30)
	_at_level(4)
	_caster.turn(true)
	_wave()
	var foes := _circle_of_leeches(spot)
	await _throw_at(foes[0].middle())
	_check(foes[0].scorch > 0.0 and foes[1].scorch == 0.0 and foes[2].scorch == 0.0, "at level 4 a Fireball hits one of them")
	_at_level(5)
	_caster.turn(true)
	_wave()
	foes = _circle_of_leeches(spot)
	await _throw_at(foes[0].middle())
	_check(foes[1].scorch > 0.0 and is_equal_approx(foes[1].scorch, foes[2].scorch) and foes[0].scorch > foes[1].scorch * 1.8, "at level 5 everybody around feels half of it")
	_check(foes[3].scorch == 0.0, "and whoever is far away does not")
	_check(range(3).all(func(i: int) -> bool: return _defense.foes.has(foes[i].id)), "one Fireball does not clear a whole group")
	for i in 3:
		foes[i].scorch = 19.0
	await _throw_at(foes[0].middle())
	_check(_magic.xp == 3 * int(_magic.rules.rewards.leech), "each of them pays once (%d XP)" % _magic.xp)
	# Next to them, on the ground.
	_wave()
	foes = _circle_of_leeches(spot)
	for i in 3:
		foes[i].scorch = 19.0
	var before := _defense.foes.size()
	var bolt := _caster._take(_caster.ability())
	_caster._charge_up(bolt, _caster.traits())
	bolt.global_position = spot + Vector3(1.6, 0.2, 0.0)
	_check(_caster._blast(bolt, bolt.global_position) == 3, "a burst on the ground beside them counts as well")
	await _step(MoveCommand.new(), 2)
	_check(_defense.foes.size() == before - 3, "for all three")
	# The last hit on a Herald takes the others along, so nobody may be hit after that.
	_wave()
	var herald := _stand_in(Kind.HERALD, spot + Vector3.UP * HollowMind.HOVER)
	herald.hits = 1
	herald.scorch = 55.0
	var other := _join(Kind.GAZER, spot + Vector3(1.0, HollowMind.HOVER, 0.5))
	other.scorch = 39.0
	await _throw_at(herald.middle())
	_check(not _defense.foes.has(herald.id) and not _defense.foes.has(other.id) and _defense.stage == Stage.SAVED, "the last blast on a Herald ends the attack cleanly")
	# Behind a wall.
	var shield := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.3, 6.0, 6.0)
	shield.add_child(shape)
	_game.add_child(shield)
	shield.global_position = spot + Vector3(1.2, 1.0, 0.0)
	_wave()
	var hidden := _stand_in(Kind.LEECH, spot + Vector3(2.6, 0, 0))
	hidden.rest = 99.0
	await _step(MoveCommand.new(), 2)
	_check(_caster._blast(bolt, spot + Vector3(0.2, 0.6, 0.0)) == 0 and _defense.foes.has(hidden.id), "a wall stops the blast")
	shield.queue_free()
	_quiet_down()
	_caster.turn(false)

# --- Level 10 ---

func _test_form() -> void:
	_at_level(10)
	_game.journey.travel(TutorialJourney.HOME)
	await _step(MoveCommand.new(), 150)
	var start := ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1)
	await _place(start)
	await _step(MoveCommand.new(), 30)
	var xp := _total_mastery()
	_check(_astral.able() and _game.hud.magic._form_box.visible, "at level 10 the Astral Form is there, with its own sign on the screen")
	_key(KEY_2)
	await _wait(2)
	_check(_astral.active and _runner.form == _astral.rules() and _runner.astral.on, "key 2 lets go of the body")
	var part := _runner.visual.model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	_check((part.get_surface_override_material(0) as ShaderMaterial).shader == AstralBody.GLASS, "skin and clothes turn into light")
	await _fly(Vector3.ZERO, 40)
	var height := _runner.global_position.y - ExpansionLayout.ground(Vector2(_runner.global_position.x, _runner.global_position.z)).y
	_check(height > 0.3 and not _runner.is_on_floor(), "the feet leave the ground (%.2f m)" % height)
	var from := _runner.global_position
	await _fly(Vector3(0.0, 0.7, -0.7), 60)
	_check(_runner.global_position.y > from.y + 6.0 and _runner.velocity.length() > 13.0, "it flies where the camera looks (%.1f m up)" % (_runner.global_position.y - from.y))
	_check(_runner.visual.active_clip == RunnerAnimator.Clip.SOAR, "with a pose of its own")
	from = _runner.global_position
	await _fly(Vector3(0.0, 0.0, 1.0), 20, true)
	_check(_runner.global_position.distance_to(from) > 4.0 and _runner.dash_cooldown_left > 0.0, "a dash is a leap through the air")
	_check(_runner.stamina.ratio() >= 0.99, "it takes no stamina")
	_key(KEY_2)
	await _wait(2)
	_check(not _astral.active and _runner.form == null and not _runner.astral.on, "key 2 ends it")
	_check((part.get_surface_override_material(0) as ShaderMaterial).shader != AstralBody.GLASS, "and the clothes are back")
	var left := _astral.essence
	_check(left > 0.2 and left < 0.8, "what is left of the reserve stays (%.2f)" % left)
	await _until_true(func() -> bool: return _runner.is_on_floor(), 400)
	_check(_runner.is_on_floor() and _total_mastery() == xp, "the runner lands on their feet, and flying is no parkour")

func _total_mastery() -> int:
	var sum := 0
	for id in ["mastery", "speed", "endurance", "agility"]:
		sum += int(_progress.attribute(id).get("xp", 0)) + 100000 * int(_progress.attribute(id).get("level", 0))
	return sum

func _test_reserve() -> void:
	_astral.essence = 1.0
	_check(_astral.take(), "it can begin again")
	var steps := 0
	while _astral.active and steps < 1000:
		steps += 1
		await _fly(Vector3.ZERO, 1)
	_check(absf(steps / 60.0 - _astral.rules().seconds) < 0.2, "a full reserve lasts five seconds (%.2f)" % (steps / 60.0))
	_check(_astral.essence < 0.01 and not _astral.take(), "an empty one does not let anybody begin")
	await _step(MoveCommand.new(), 60 * 11)
	_check(_astral.essence > 0.4 and _astral.essence < 0.6, "after eleven seconds it is half full (%.2f)" % _astral.essence)
	await _step(MoveCommand.new(), 60 * 11)
	_check(is_equal_approx(_astral.essence, 1.0), "and then full again")
	# High above nothing.
	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	_astral.take()
	_runner.global_position = Vector3(70.0, 20.0, -60.0)
	_runner.reset_physics_interpolation()
	await _frames(60)
	_check(_astral.active and _runner.global_position.y > 15.0, "beyond the edge it still flies")
	_astral.essence = 0.01
	await _frames(500)
	_check(not _astral.active and _runner.is_on_floor(), "whoever runs out of it there is caught by a rift")
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true
	await _until_true(func() -> bool: return not _game.journey.travelling, 400)

func _test_not_now() -> void:
	_astral.essence = 1.0
	await _place(ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1))
	await _step(MoveCommand.new(), 20)
	_game.challenges.start(_game.challenges.routes[0])
	await _step(MoveCommand.new(), 5)
	_key(KEY_2)
	await _wait(3)
	_check(not _astral.active and "Trials are run on foot" in _labels(_game.hud), "nobody flies through a trial, and the screen says why")
	_game.challenges.clear()
	await _step(MoveCommand.new(), 5)
	_astral.take()
	_check(_astral.active, "after the trial it works again")
	_game.challenges.start(_game.challenges.routes[0])
	await _step(MoveCommand.new(), 3)
	_check(not _astral.active and _runner.form == null, "and the start of a trial ends it")
	_game.challenges.clear()
	await _step(MoveCommand.new(), 5)
	_astral.take()
	_game.journey.travel(TutorialJourney.WELL)
	await _step(MoveCommand.new(), 5)
	_check(not _astral.active and not _runner.astral.on, "a rift takes the body along")
	await _until_true(func() -> bool: return not _game.journey.travelling, 900)
	await _step(MoveCommand.new(), 60)
	_check(_game.journey.place == TutorialJourney.WELL and _runner.form == null, "and arrives with it")
	_astral.essence = 1.0
	_game.pause()
	_check(not _astral.take(), "nothing happens behind a page")
	_game.resume()

func _test_strike() -> void:
	_wave()
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	await _place(spot + Vector3(-3.0, 0.1, 0.0))
	await _step(MoveCommand.new(), 20)
	var hurts := [0]
	_defense.runner_hurt.connect(func() -> void: hurts[0] += 1)
	_astral.essence = 1.0
	_astral.take()
	await _fly(Vector3.ZERO, 40)
	var foe := _stand_in(Kind.GAZER, _runner.global_position + Vector3.UP * 0.2)
	foe.rest = 99.0
	await _fly(Vector3.ZERO, 30)
	_check(hurts[0] == 0 and _defense.foes.has(foe.id), "the Hollow reach right through somebody made of light")
	foe.place = _runner.global_position + Vector3(3.5, 0.2, 0.0)
	_astral.essence = 1.0
	await _fly(Vector3.RIGHT, 40)
	_check(not _defense.foes.has(foe.id) and hurts[0] == 0, "flying through one brings it down")
	_astral.leave()
	_quiet_down()

func _test_blue_fire() -> void:
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	await _place(spot + Vector3(-8.0, 0.1, 0.0))
	_game.camera.face(Vector3.RIGHT)
	await _step(MoveCommand.new(), 30)
	_caster.turn(true)
	_wave()
	var gazer := _stand_in(Kind.GAZER, spot + Vector3.UP * HollowMind.HOVER)
	gazer.rest = 99.0
	var special := [0]
	_caster.thrown.connect(func(_number: int, _from: Vector3, _way: Vector3, traits: int) -> void: special[0] = traits)
	_astral.essence = 1.0
	_astral.take()
	var price := _caster.price()
	var needed := await _burn(gazer)
	_check(needed == 1 and not _defense.foes.has(gazer.id), "one ball of blue fire is enough for a Gazer")
	_check(special[0] == MagicCaster.Trait.WIDE | MagicCaster.Trait.ASTRAL, "friends hear what kind of fire it was")
	_check(price < _caster.ability().cost, "and it costs less energy")
	_astral.leave()
	_caster.show_other(0, spot + Vector3(-6, 1.4, 0), Vector3.RIGHT, 3)
	var bolt := _caster._flying.back() as MagicBolt
	_check(bolt.astral and bolt.area > _caster.ability().area, "a friend's blue fire looks like it")
	_caster.show_other(0, spot + Vector3(-6, 1.4, 0), Vector3.RIGHT, 255)
	await _step(MoveCommand.new(), 200)
	_check(_caster._flying.is_empty(), "and goes out by itself")
	_caster.turn(false)
	_quiet_down()

func _test_friends() -> void:
	var friend := RemoteRunner.new()
	_game.add_child(friend)
	friend.set_process(false)
	await _wait(2)
	var state := RunnerState.new()
	state.clip = RunnerAnimator.Clip.SOAR
	state.fraction = 0.9
	state.wall_side = -0.4
	state.position = _runner.global_position + Vector3(2, 1, 0)
	state.time = 1000
	var again := RunnerState.decode(state.encode())
	_check(again != null and again.clip == RunnerAnimator.Clip.SOAR and absf(again.wall_side + 0.4) < 0.02, "the flight fits in a report")
	friend.receive(again, 1000.0)
	friend.advance(0.016, 1200.0)
	await _wait(2)
	_check(friend.astral.on, "a friend in the Astral Form is made of light too")
	var walking := RunnerState.decode(state.encode())
	walking.clip = RunnerAnimator.Clip.IDLE
	walking.time = 1100
	friend.receive(walking, 1100.0)
	friend.advance(0.5, 1900.0)
	friend.advance(0.016, 1916.0)
	_check(not friend.astral.on, "until they come back")
	friend.queue_free()
	await _wait(2)

func _test_pages() -> void:
	root.content_scale_size = Vector2i(PAGE)
	_game._freeze()
	_game.hud.show_journal(null, "", true)
	await _wait(6)
	var page := _game.hud._body.find_children("*", "MasteryPage", true, false)[0] as MasteryPage
	var words := _labels(_game.hud._body)
	_check("Area %.1f m" % _magic.rules.find("fireball").area_at(_magic.reach()) in words and not "NOT YET USABLE" in words, "the Mastery tab shows the reach of Fireball")
	page._pick("astral_form")
	await _wait(3)
	words = _labels(_game.hud._body)
	_check("Ready to use" in words and "Lasts 5 s" in words and "Begin or end" in words, "and how the Astral Form works")
	var panel := _game.hud._modal_panel.get_global_rect()
	_check(panel.position.y >= 0.0 and panel.end.y <= PAGE.y, "and still fits on the screen (%d high)" % panel.size.y)
	_game.resume()
	await _wait(3)
	_at_level(4)
	_game.hud.arcane._queue.clear()
	await _until_true(func() -> bool: return not _game.hud.arcane.is_busy(), 1500)
	for i in 30:
		if _magic.level < 5:
			_magic.award("grow %d" % i, "herald")
	await _until_true(func() -> bool: return "WIDE BLAST" in _labels(_game.hud.arcane), 600)
	_check("WIDE BLAST" in _labels(_game.hud.arcane), "level 5 tells what is new")

func _test_old_save() -> void:
	# What a save of 1.0 holds for somebody who reached the top.
	_magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": 10, "xp": 0, "unlocked": ["fireball", "astral_form"]})
	_check(_astral.able() and _astral.essence == 1.0 and _caster.ability().wide_at(_magic.level), "a save from 1.0 at level 10 has both at once")
	_magic.restore({})
	_check(not _astral.able(), "a new one has neither")
