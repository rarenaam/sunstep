extends "res://tools/update_10_test.gd"
## Missions: the generator, asking Tharser for one, whole missions played by a
## test runner, the Hollow in them, falling, leaving, the way on to the next
## one, friends, and what a save keeps.

const PILOT := preload("res://tools/mission_pilot.gd")
const RULES := preload("res://resources/mission_rules.tres")
const Goal := MissionPlan.Goal
const Kit := MissionPlan.Kit

var _missions: MissionRun
var _journey: TutorialJourney

func _run() -> void:
	_save_path = "user://update_12_test.json"
	_forget()
	_test_plans()
	_test_reach()
	await _begin_game()
	_missions = _game.missions
	_journey = _game.journey
	_missions.dice.seed = 5
	await _test_not_yet()
	await _test_asking()
	await _test_first()
	await _test_next()
	await _test_crystals()
	await _test_falling()
	await _test_leaving()
	await _test_again()
	await _test_herald()
	await _test_many()
	await _test_magic()
	await _test_friends()
	await _test_home()
	await _test_pages()
	_test_memory()
	print("SUNSKIP 1.2 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

# --- The generator ---

func _print_of(plan: MissionPlan) -> String:
	return str(plan.goal, plan.land, plan.anchor, plan.par, plan.crossings.map(func(way: MissionPlan.Crossing) -> Array: return way.pieces),
		plan.isles.map(func(isle: SkyIsle) -> Array: return [isle.center, isle.lift, isle.hills]), plan.crystals.map(func(stone: MissionPlan.Crystal) -> Vector3: return stone.foot))

func _test_plans() -> void:
	_check(_print_of(MissionPlan.make(9, 41, Kit.AWAKENED)) == _print_of(MissionPlan.make(9, 41, Kit.AWAKENED)), "the same numbers give the same mission")
	var seen := {}
	for i in 60:
		seen[_print_of(MissionPlan.make(9, i))] = true
	_check(seen.size() == 60, "sixty other numbers give sixty other missions")
	var lengths := []
	var pieces := []
	var gaps := []
	for level: int in [1, 5, 12, 20, 35, 60]:
		var length := 0.0
		var count := 0
		for i in 12:
			var plan := MissionPlan.make(level, i)
			length += plan.length()
			for way in plan.crossings:
				count += way.pieces.size()
		lengths.append(length)
		pieces.append(count)
		gaps.append(RULES.hardness(level))
	var grows := func(row: Array) -> bool: return range(1, row.size()).all(func(i: int) -> bool: return row[i] > row[i - 1])
	_check(grows.call(lengths) and grows.call(pieces) and lengths[-1] > lengths[0] * 12.0, "missions keep getting bigger")
	_check(grows.call(gaps) and gaps[-1] < 1.0, "and harder, without ever reaching the end of it")
	var goals := {}
	var fits := true
	var apart := true
	for level in range(1, 61):
		for bay in 2:
			var plan := MissionPlan.make(level, level * 31 + bay, level % 3, bay)
			goals[plan.goal] = true
			if level % 5 == 0 and plan.goal != Goal.HERALD:
				fits = false
			for i in plan.isles.size():
				var isle := plan.isles[i]
				fits = fits and absf(isle.center.x - Drift.BAYS[bay].x) < 370.0 and isle.lift > 0.0 and isle.lift < 60.0
				for j in i:
					apart = apart and isle.center.distance_to(plan.isles[j].center) > isle.reach + plan.isles[j].reach
			for stone in plan.crystals:
				fits = fits and stone.isle > 0 and plan.isles[stone.isle].margin(Vector2(stone.foot.x, stone.foot.z)) > 2.0
	_check(goals.size() == 3, "there are ways to cross, crystals to break and Heralds to beat")
	_check(fits, "every mission stays in its own part of the sky")
	_check(apart, "and none of its lands touch each other")
	_check(MissionPlan.make(9999, 7).crossings.size() > 8 and MissionPlan.make(123456, 7).level == 9999, "even mission 9999 exists")

## No jump asks for more than the runner can do.
func _test_reach() -> void:
	var widest := 0.0
	var trained := true
	for level in range(1, 90, 4):
		for number in 6:
			var plan := MissionPlan.make(level, number * 17 + level)
			for way in plan.crossings:
				trained = trained and not way.kinds.has("leap") and not way.kinds.has("wall")
				var before: Dictionary = {}
				for piece in way.pieces:
					if piece.kind in ["rail", "gate"]:
						continue
					if not before.is_empty() and piece.kind in ["stone", "crumbler", "rest", "deck"] and before.kind in ["stone", "crumbler", "rest", "deck"]:
						var away: Vector3 = piece.at - before.at
						var gap: float = (away * Vector3(1, 0, 1)).length() - (piece.size.z + before.size.z) * 0.5
						widest = maxf(widest, gap / MissionPlan.reach(piece.at.y - before.at.y))
					before = piece
	_check(widest > 0.6 and widest < 0.93, "the widest gap takes %d%% of the longest jump" % roundi(widest * 100.0))
	_check(trained, "and who has no training never meets a wall run or a double jump")

# --- Asking for one ---

func _test_not_yet() -> void:
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and not _button_texts().contains("mission"), "Tharser has no mission for somebody who can not move yet")
	_game.resume()
	for id: String in TutorialJourney.LESSONS:
		_progress.learn(id)
	_progress.meet_guide()

func _ask() -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)
	await _answer("Do you have a mission for me?")

func _test_asking() -> void:
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)
	_check(not _button_texts().contains("mission"), "nor for somebody without magic")
	_game.resume()
	_magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true})
	await _wait(3)
	_key(KEY_E)
	await _wait(3)
	await _answer("Tell me")
	_check("They drift" in _said(), "the first time he explains the Drift")
	await _answer("What will I find out there?")
	_check("I catch you" in _said(), "and what happens there")
	await _answer("Show me one")
	var first := _missions.offer
	_check(first != null and first.level == 1 and "Mission 1" in _said(), "then he offers mission 1")
	_check(_missions.offer_world != null and not _missions.offer_world.visible and not _missions.is_open(), "which already takes shape far away")
	await _answer("Look for another one")
	_check(_missions.offer != first and _missions.offer.seed_value != first.seed_value and _missions.offer.level == 1, "he can look for another one")
	_check(not _button_texts().contains("lighter"), "there is nothing lighter than the first")
	await _answer("Not now")
	_check(_missions.offer == null and _missions.offer_world == null and not _missions.is_open(), "saying no leaves nothing behind")
	await _ask()
	_check("Mission 1" in _said(), "from now on he comes to the point")
	_check(_fits_screen(), "and all of his answers fit on the screen")

func _fits_screen() -> bool:
	return _game.hud._body.find_children("*", "Button", true, false).all(func(button: Button) -> bool:
		return button.get_global_rect().end.y <= root.get_visible_rect().size.y)

func _beside_guide() -> Vector3:
	return _journey.guide.global_position + Basis(Vector3.UP, _journey.guide.rotation.y) * Vector3(0.0, 0.15, -1.5)

# --- Playing ---

func _travelled() -> bool:
	for i in 900:
		await _step(MoveCommand.new(), 1)
		if _missions.inside and not _journey.travelling:
			return true
	return false

func _pilot() -> PILOT:
	var pilot := PILOT.new()
	pilot.plot(_missions, _runner)
	return pilot

## Plays on until the ring burns, or for so many seconds.
func _play(pilot: PILOT, seconds: float) -> bool:
	for i in roundi(seconds * 60.0):
		await _step(pilot.play(_missions, STEP), 1)
		_runner._watch_footing(STEP)
		if _journey.travelling:
			while _journey.travelling:
				await _step(MoveCommand.new(), 1)
			pilot.recover()
		if _missions.ready() and _missions.stage == MissionRun.Stage.OPEN and _runner.global_position.distance_to(_missions.plan.anchor) < 5.0 and _runner.is_on_floor():
			await _step(MoveCommand.new(), 20)
			_game._open_interaction(_missions.world.anchor.target)
			return _missions.stage == MissionRun.Stage.LIT
	return false

func _test_first() -> void:
	var seen := [false]
	_journey.moved.connect(func(place: String) -> void: seen[0] = seen[0] or place == Drift.ID)
	await _answer("Open the rift")
	_check(_game.hud.page.is_empty() and _missions.is_open(), "yes opens it")
	_check(await _travelled() and seen[0] and _journey.place == Drift.ID, "his rift leads to the Drift")
	await _step(MoveCommand.new(), 20)
	_check(_runner.is_on_floor() and _missions.plan.isles[0].margin(Vector2(_runner.global_position.x, _runner.global_position.z)) > 1.0, "the runner stands on the first piece of land")
	_check(_missions.world.visible and _game.hud.mission.visible, "the land and its panel show")
	_check(not _progress.visited.has(Drift.ID), "the Drift is no island on the map")
	_check(_missions.elapsed == 0.0, "the clock waits for the first steps")
	var before := _progress.attribute("mastery").xp as int + int(_progress.attribute("mastery").level) * 1000
	var done := await _play(_pilot(), 120.0)
	_check(done, "the test runner reaches the anchor and lights it")
	_check(_missions.world.anchor.lit and _missions.elapsed > 3.0, "the ring burns")
	var result := _missions.result
	_check(result != null and result.stars == 3 and result.rose and _progress.mission_level == 2 and _progress.missions_done == 1 and _progress.mission_stars == 3, "three stars, and mission 2 is next")
	_check(result.xp == RULES.xp(1, 3, 1) and int(_progress.attribute("mastery").xp) + int(_progress.attribute("mastery").level) * 1000 > before, "with XP for it")
	await _step(MoveCommand.new(), 200)
	_check(_game.hud.page == "dialogue" and "Three stars" in _said() and "mission 2 is waiting" in _said(), "the result comes up by itself")
	_check(_choices().has("On to mission 2") and _choices().has("Back to Tharser"), "with the way on and the way back")

func _test_next() -> void:
	var old := _missions.plan
	var sky := []
	_missions.went_on.connect(func() -> void: sky.append(_game.valley.mood.here))
	await _answer("On to mission 2")
	_check(_missions.plan != old and _missions.plan.level == 2 and _missions.plan.bay != old.bay, "the next one is built in the other bay")
	for i in 900:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions._going:
			break
	_check(_missions.plan.isles[0].margin(Vector2(_runner.global_position.x, _runner.global_position.z)) > 1.0 and _missions._old_world == null, "the ring leads straight there and the old land is gone")
	var hues: Array = MissionRun.MOODS[_missions.plan.land]
	_check(sky.size() == 1 and _game.valley.mood._fixed() == hues[_missions.plan.seed_value % 2] and "Mission 2" in _all_text(_game.hud), "light, clouds and words change with it")
	_check(_missions.falls == 0 and _missions.result == null and _missions.stage == MissionRun.Stage.OPEN, "with a clean slate")

func _begin(level: int, number: int) -> PILOT:
	if not _game.hud.page.is_empty():
		_game.resume()
	_missions.prepare(level, number)
	_missions.begin()
	for i in 1200:
		await _step(MoveCommand.new(), 1)
		if _missions.inside and not _journey.travelling and not _missions._going and _missions.plan.level == level:
			break
	return _pilot()

func _test_crystals() -> void:
	# Mission 2 always has crystals.
	_check(_missions.plan.goal == Goal.CLEANSING and _missions.crystals_left() == 2 and not _missions.ready(), "mission 2 is held down by two dark crystals")
	_check("Dark crystals  2 of 2" in _all_text(_game.hud.mission), "the panel says so")
	_missions.touch()
	_check(_missions.stage == MissionRun.Stage.OPEN, "and its ring does not answer yet")
	var fell := [0]
	var count := func(_kind: Kind, _way: String) -> void: fell[0] += 1
	_missions.foe_fell.connect(count)
	_check(await _play(_pilot(), 150.0), "the test runner breaks them and lights the ring")
	_check(fell[0] > 0 and _missions.crystals_left() == 0 and _missions.foes.is_empty(), "the Hollow came, and they are gone now")
	_missions.foe_fell.disconnect(count)
	_check(_defense.foes.is_empty() and not _defense.fighting(), "Wellspring had nothing to do with it")

func _all_text(node: Node) -> String:
	return " ".join(node.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text))

func _test_falling() -> void:
	var pilot := await _begin(6, 603)
	var carried := [0]
	_missions.carried_across.connect(func() -> void: carried[0] += 1)
	for i in 600:
		await _step(pilot.command(STEP), 1)
		_runner._watch_footing(STEP)
		if pilot.index >= 4 and _runner.is_on_floor():
			break
	var before := _missions.falls
	var spots := []
	for i in RULES.patience:
		_runner.place_at(_runner.global_position + Vector3(14.0, -4.0, 0.0), 0.0)
		for k in 400:
			await _step(MoveCommand.new(), 1)
			_runner._watch_footing(STEP)
			if k > 5 and not _journey.travelling and _runner.is_on_floor():
				break
		spots.append(_runner.global_position)
	_check(_missions.falls == before + RULES.patience, "every fall is counted")
	_check(spots[0].distance_to(spots[1]) < 1.5 and _missions.plan.depth_at(spots[0]) - 3.0 < spots[0].y, "and ends at the last safe place")
	_check(carried[0] == 1 and spots[-1].distance_to(spots[0]) > 5.0, "after %d falls Tharser carries somebody across" % RULES.patience)

func _test_leaving() -> void:
	await _step(MoveCommand.new(), 20)
	_key(KEY_X)
	await _wait(3)
	_check(_game.hud.page == "leave", "X asks whether to leave")
	await _answer("Back to Tharser")
	for i in 600:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions.inside:
			break
	_check(_journey.place != Drift.ID and not _missions.inside and not _missions.is_open(), "leaving closes the mission")
	_check(_runner.global_position.distance_to(_journey.guide.global_position) < 9.0 and _missions.world == null and Drift.plan == null, "and leads back to Tharser")
	_check(_progress.mission_level == 3, "it costs nothing")

func _shape() -> Array:
	var plan: MissionPlan = _missions.plan
	var from: Vector2 = Drift.BAYS[plan.bay]
	return plan.isles.map(func(isle: SkyIsle) -> Vector3: return Vector3(isle.center.x - from.x, isle.lift, isle.center.y - from.y))

func _same(one: Array, two: Array) -> bool:
	return one.size() == two.size() and range(one.size()).all(func(i: int) -> bool: return one[i].distance_to(two[i]) < 0.05)

func _enter() -> void:
	for i in 1200:
		await _step(MoveCommand.new(), 1)
		if _missions.inside and not _journey.travelling and not _missions._going and _missions.stage == MissionRun.Stage.OPEN:
			break

## Whoever does not make it tries the same mission again.
func _test_again() -> void:
	var level := _progress.mission_level
	await _ask()
	_check(_choices().has("Open the rift") and _missions.offer.level == level, "a mission nobody tried yet is new")
	await _answer("Open the rift")
	await _enter()
	var number := _missions.plan.seed_value
	var shape := _shape()
	var bay := _missions.plan.bay
	_key(KEY_X)
	await _wait(3)
	_check("same mission again" in _all_text(_game.hud._body), "leaving says that it can be tried again")
	await _answer("Start over")
	await _enter()
	_check(_missions.plan.seed_value == number and _missions.plan.bay != bay and _same(_shape(), shape), "starting over gives exactly the same land")
	_check(_missions.falls == 0 and _missions.elapsed < 1.0 and _missions.crystals_left() == _missions.plan.crystals.size(), "from the beginning")
	_missions.leave()
	for i in 600:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions.inside:
			break
	# As if the game was closed and opened again.
	var state: Dictionary = JSON.parse_string(JSON.stringify(_progress._snapshot()))
	_progress.unfinished.clear()
	var again := ParkourProgress.new()
	again._apply_state(state)
	_progress.unfinished = again.unfinished.duplicate(true)
	again.free()
	await _place(_beside_guide())
	await _ask()
	_check(_missions.offer.seed_value == number and _missions.offer.level == level and "just as you left it" in _said(), "Tharser has the same mission back, also after the game was closed")
	_check(_fits_screen(), "and says so on one screen")
	await _answer("Look for another one")
	_check(_missions.offer.seed_value != number and _missions.offer.level == level and not "just as you left it" in _said(), "another one is still possible")
	_game.resume()
	await _wait(3)
	await _ask()
	_check(_missions.offer.seed_value == number, "looking does not lose the first one")
	await _answer("Try it again")
	await _enter()
	_check(_same(_shape(), shape), "and it is the same place")
	_missions._set_crystals(0)
	_missions._finish()
	_check(not _progress.unfinished.has(level) and _progress.mission_level == level + 1, "once the anchor burns it is done")
	_missions.leave()
	for i in 600:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions.inside:
			break
	_progress.mission_level = level

func _test_herald() -> void:
	var pilot := await _begin(5, 501)
	_check(_missions.plan.goal == Goal.HERALD and not _missions.ready() and _missions.herald() == null, "every fifth mission has a Herald, that waits at the end")
	_check(await _play(pilot, 240.0), "it can be beaten, and then the ring can be lit")
	_check(_missions.beaten and _missions.gloom() == 0.0, "the sky clears")

func _test_many() -> void:
	var done := 0
	var numbers := [[4, 11], [7, 12], [9, 13], [14, 14]]
	for pair: Array in numbers:
		var pilot := await _begin(pair[0], pair[1])
		if await _play(pilot, 300.0):
			done += 1
		else:
			print("  not done: mission ", pair, " at ", pilot.here(), " crystals ", _missions.crystals_left())
	_check(done == numbers.size(), "other missions can be done too, without any training (%d of %d)" % [done, numbers.size()])

func _test_magic() -> void:
	await _begin(2, 77)
	_magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": 5, "xp": 0, "unlocked": ["fireball"]})
	_check(_caster.field() == _missions, "magic aims at the Hollow of the mission")
	var xp := _magic.xp
	_missions.scorch({"crystal": 0}, HollowField.CRYSTAL_TOUGHNESS * _missions.hardened())
	_check(_missions.crystals_left() == _missions.plan.crystals.size() - 1 and _magic.xp > xp, "fire breaks its crystals and teaches magic")

# --- Friends ---

## A second game, without a screen of its own: it follows the reports.
func _test_friends() -> void:
	var said := []
	_missions.asked.connect(func(request: PackedByteArray) -> void: said.append(request))
	_missions.leave()
	for i in 600:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions.inside:
			break
	# What a host's game would say about its mission.
	var bay: Vector2 = Drift.BAYS[0]
	var there := [Vector3(bay.x, 12.0, bay.y)]
	_missions.others = func() -> Array: return there
	_missions.prepare(8, 808)
	_missions._open_offer()
	var twin := _print_of(_missions.plan)
	_missions._set_crystals(_missions.standing & ~1)
	var foe := _missions.add(Kind.LEECH, _missions.plan.ground(_missions.plan.isles[1], _missions.plan.isles[1].center))
	var at := foe.place
	var report := _missions.report()
	_check(report.size() > MissionRun.HEADER and report.size() < 260, "a mission fits in a small report")
	_missions._close()
	_missions.lead(false)
	var called := [0]
	_missions.invited.connect(func() -> void: called[0] += 1)
	_missions.take_report(report)
	_check(called[0] == 1 and _missions.is_open() and _print_of(_missions.plan) == twin, "a friend's game builds exactly the same mission")
	_check(_missions.standing & 1 == 0 and _missions.foes.size() == 1 and _missions.foes.values()[0].goal.distance_to(at) < 0.1, "with the same crystals and Hollow in it")
	_check(_missions.can_follow(), "and can go there")
	await _ask()
	_check("Your friends are out there" in _said(), "Tharser knows where they are")
	_game.resume()
	_key(KEY_J)
	_check(await _travelled(), "J leads there as well")
	said.clear()
	var wish := _missions.prepare(3, 4242)
	var way := wish.kit
	_missions.begin()
	_check(said.size() == 1 and said[0].size() <= NetSession.MISSION_ASK and said[0].decode_u32(5) == 4242 and said[0][4] == way, "a guest asks for exactly the mission that Tharser showed")
	said.clear()
	_missions._break_crystal(1)
	_check(said.size() == 1 and said[0][0] == HollowField.Ask.SHATTER, "what this runner breaks goes to the host")
	_missions._set_crystals(0)
	_missions.touch()
	_check(_missions.stage == MissionRun.Stage.OPEN and said[-1][0] == HollowField.Ask.LIGHT, "and so does lighting the ring")
	report[2] = MissionRun.Stage.LIT
	report.encode_u16(0, 9)
	var level := _progress.mission_level
	_missions.take_report(report)
	_check(_missions.stage == MissionRun.Stage.LIT and _missions.result != null and _progress.mission_level == level + 1, "when it burns everybody is paid, and moves up one mission at a time")
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2, 3]), report.slice(0, 21)]:
		_missions.take_report(junk)
	var odd := report.duplicate()
	odd.encode_float(16, NAN)
	odd.encode_u16(20, 999)
	_missions.take_report(odd)
	_check(_missions.is_open() and _missions.plan.level == 8, "nonsense changes nothing")
	await _step(MoveCommand.new(), 30)
	_missions.lead(true)
	_missions.others = func() -> Array: return []
	_missions.take_request(PackedByteArray(), Vector3.ZERO)
	_missions.take_request(PackedByteArray([HollowField.Ask.SHATTER, 200]), Vector3.ZERO)
	_check(_missions.is_open() and _missions.leading, "without the host the mission goes on alone")

func _test_home() -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	_missions.leave()
	for i in 600:
		await _step(MoveCommand.new(), 1)
		if not _journey.travelling and not _missions.inside:
			break
	_check(_missions.world == null and ValleyGround.drifting.is_empty() and _journey.place != Drift.ID, "back home nothing of the Drift is left")
	await _place(_beside_guide())
	_check(_runner.is_on_floor(), "and the valley is as it was")
	await _ask()
	await _answer("Something lighter")
	_check(_missions.offer.level < _progress.mission_level and _choices().has("My own level"), "a lighter mission is always possible")
	_check(_fits_screen(), "and the longest list of answers fits on the screen")
	_game.resume()

func _test_pages() -> void:
	_check(_button_texts_of_journal().has("Missions"), "the Field guide has a Missions tab")
	_game._freeze()
	_game.hud.show_journal()
	await _open_tab("Missions")
	var words := _all_text(_game.hud._body)
	_check("Mission %d" % _progress.mission_level in words and "carries you across" in words, "that tells which one is next and how it works")
	_check(_game.hud._body.get_global_rect().end.y <= root.get_visible_rect().size.y + 1.0, "and fits on the screen")
	_game.resume()
	var tips := _game.hints._all.map(func(hint: FieldHints.Hint) -> String: return hint.id)
	_check(tips.has("mission") and tips.has("anchor"), "there are tips about missions")

func _test_memory() -> void:
	var state: Dictionary = _progress._snapshot()
	var again := ParkourProgress.new()
	again._apply_state(state)
	_check(again.mission_level == _progress.mission_level and again.missions_done == _progress.missions_done and again.mission_stars == _progress.mission_stars and again.mission_level > 3, "a save keeps the missions")
	state.erase("missions")
	again._apply_state(state)
	_check(again.mission_level == 1 and again.missions_done == 0, "a save from before 1.2 starts at mission 1")
	again._apply_state({"missions": {"level": "x", "done": -4, "stars": INF}})
	_check(again.mission_level == 1 and again.missions_done == 0, "and a damaged one does no harm")
	again.free()
