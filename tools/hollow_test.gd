extends "res://tools/lore_test.gd"
## The Hollow on Wellspring: the island and its climbs, how they are beaten, a
## whole defence from the first touch to the reward, and losing. The helpers
## that steer the runner come from the lore test.

const Stage := IslandDefense.Stage
const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
## The way up every stone, seen from its own frame.
const CLIMBS := [
	["the three steps", Vector3(-0.1, 0, -8.6), Vector3(-0.1, 0.95, -5.6), Vector3(0.2, 1.95, -3.05), Vector3(0, 2.95, 0)],
	["the two ledges", Vector3(0, 0, 6.6), Vector3(0, 2.0, 2.9), Vector3(0, 3.85, 0.7)],
	["the fallen column", Vector3(0.1, 0, -11.6), Vector3(0.0, 1.50, -5.9), Vector3(0.0, 2.3, -3.6), Vector3(0, 3.30, 0)],
	["the half arch", Vector3(-0.1, 0, 9.6), Vector3(-0.1, 1.85, 6.5), Vector3(0.1, 3.0, 3.75), Vector3(0, 4.10, 0)],
	["the floating stones", Vector3(-3.0, 0, 0), Vector3(2.7, 0.35, 0.2), Vector3(6.5, 0.85, -0.3), Vector3(10.6, 1.35, 0)]
]

var _defense: IslandDefense
var _ways := {}
var _hurts := 0

func _run() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = ""
	_game.show_title = false
	_game.preferences.file_path = ""
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_progress = _game.progress
	_defense = _game.defense
	_defense.mind.random.seed = 12
	_defense.foe_fell.connect(func(_kind: Kind, way: String) -> void: _ways[way] = int(_ways.get(way, 0)) + 1)
	_defense.runner_hurt.connect(func() -> void: _hurts += 1)
	_runner.automatic_simulation = false
	await _step(MoveCommand.new(), 12)

	await _test_first_sign()
	await _test_way_there()
	await _test_ground()
	await _test_climbs()
	await _test_moves()
	await _test_touch()
	await _test_defense()
	await _test_words_after()
	await _test_guardian()
	await _test_losing()
	_test_group()
	await _test_reports_of_the_attack()
	await _test_memory()

	print("SUNSKIP HOLLOW QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_first_sign() -> void:
	_check(_defense.healed and _defense.life == 1.0 and _defense.foes.is_empty() and _defense.gloom() == 0.0, "Wellspring is green as long as the mark is asleep")
	await _speak_to(_game.journey.guide.target)
	_check(not _choices().has("Take me to Wellspring"), "Tharser does not take anybody there yet")
	_key(KEY_ESCAPE)
	await _wait(3)
	var suns := ExpansionLayout.tokens().keys()
	for i in 3:
		_progress.collect(suns[i])
	for id: String in TutorialJourney.LESSONS:
		_progress.learn(id)
	await _step(MoveCommand.new(), 20)
	_check(_progress.phase == 2 and not _defense.healed and _defense.foes.size() == 3, "the Hollow come as soon as the mark wakes up")
	await _step(MoveCommand.new(), 300)
	_check(_defense.life < 0.8, "the color begins to leave the island")
	_check(not _game.hud.attack.is_busy(), "the news waits until the mark has had its moment")
	await _step(MoveCommand.new(), 420)
	_check(_game.hud.attack.is_busy() and "The east turns grey" in _labels(_game.hud.attack), "then the runner hears that the east turns grey")
	await _step(MoveCommand.new(), 300)
	_check(is_equal_approx(_defense.life, IslandDefense.RESTING) and not "The east turns grey" in _labels(_game.hud.attack), "the well is left with a little Essence")
	await _speak("Finn")
	await _answer("What is that grey island?")
	_check("Wellspring" in _said(), "Finn knows its name")
	_key(KEY_ESCAPE)
	await _wait(3)
	await _speak("Owen")
	await _answer("Have you seen the grey island?")
	_check("the last time" in _said(), "Owen has seen this before")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_way_there() -> void:
	# Tharser only takes somebody there who can do something about it.
	_progress.magic.restore({"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true})
	_progress.chronicle.tell("pieces")
	await _speak_to(_game.journey.guide.target)
	_check("Wellspring" in _said(), "Tharser says what happened to Wellspring")
	await _answer("What do they want?")
	_check("Essence" in _said(), "and what the Hollow want there")
	await _answer("Take me to Wellspring")
	_check(_game.journey.travelling, "the rift takes the runner along")
	await _step(MoveCommand.new(), 90)
	var at := _runner.global_position
	_check(_game.journey.place == TutorialJourney.WELL and _runner.is_on_floor() and ValleyGround.isle_at(Vector2(at.x, at.z)).id == "wellspring", "it ends on Wellspring")
	_check(_game.hud._place.text == "Wellspring" and _game.hud.attack._card.visible and _game.hud.attack._moves.visible, "the screen shows the well and how to fight")
	_check(_game.valley.mood.gloom > 0.5, "the sky is dark above the island")
	_check(_game.journey.guide.global_position.distance_to(at) < 9.0, "Tharser holds the rift open")
	await _speak_to(_game.journey.guide.target)
	await _answer("How do I fight them?")
	_check("dash through them" in _said(), "Tharser explains how to fight without a weapon")
	await _answer("I am ready")
	await _speak_to(_game.journey.guide.target)
	await _answer("Take me back to Willow Run")
	await _step(MoveCommand.new(), 90)
	_check(_game.journey.place == TutorialJourney.HOME and _game.hud._place.text == "Willow Run" and _game.valley.mood.gloom == 0.0, "the way back leads home, into the daylight")
	await _speak_to(_game.journey.guide.target)
	_check("felt it before" in _said(), "Tharser only tells the news once")
	await _answer("Take me to Wellspring")
	await _step(MoveCommand.new(), 8)
	_game.hud.on_hurt()
	_runner.recovered.emit()
	await _step(MoveCommand.new(), 90)
	_check(_game.journey.place == TutorialJourney.WELL and not _game.journey.travelling, "nothing can cut a journey short")

func _test_ground() -> void:
	var space := _game.get_world_3d().direct_space_state
	var worst := 0.0
	for ring in 9:
		for spoke in 16:
			var point := Wellspring.WELL + Vector2.from_angle((spoke + ring * 0.4) * TAU / 16.0) * (0.3 + ring * 0.6)
			var level := Wellspring.floor_at(point)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(point.x, level + 0.9, point.y), Vector3(point.x, level - 0.9, point.y), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				worst = INF
			elif Vector3(hit.position).y - level < 0.7:
				# The four posts are higher than the floor around them.
				worst = maxf(worst, absf(Vector3(hit.position).y - level))
	_check(worst < 0.14, "the Hollow and the runner stand on the same floor (%.2f m apart)" % worst)
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(8.5, 0), 0.1))
	await _go(ExpansionLayout.ground(Wellspring.WELL + Vector2(1.0, 0)), 0.6)
	_check(_toward(ExpansionLayout.ground(Wellspring.WELL)).length() < 2.0, "the terrace can be walked up without a jump")

func _test_climbs() -> void:
	_quiet_down()
	_progress._unlocked.clear()
	for i in CLIMBS.size():
		await _climb(i)
		_check(_near(Wellspring.perch(i)), "%s can be climbed without any ability" % CLIMBS[i][0])
	for k: int in [3, 2]:
		await _leap(_foothold(4, k))
	await _leap(_foothold(4, 1))
	_check(_near(_foothold(4, 1)), "and the floating stones also lead back")

	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	_runner.place_at(ExpansionLayout.ground(Wellspring.ARRIVAL, 0.1), 0.0)
	await _frames(40)
	_runner.global_position = Wellspring.perch(4) + Vector3(0, -3, 4)
	_runner.reset_physics_interpolation()
	await _frames(420)
	_check(_runner.is_on_floor() and _defense.on_island(_runner.global_position), "whoever falls off Wellspring ends up on it again")
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true

## What beats the Hollow, and what does not.
func _test_moves() -> void:
	_quiet_down()
	_progress._unlocked = {"ground_dash": true, "double_jump": true}
	_defense._clock = 0.0
	_defense.standing = 1 << 1
	_defense._due[1] = 9999.0
	_defense._change_stage(Stage.WAVE)
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))

	var leech := _stand_in(Kind.LEECH, spot)
	await _place(spot + Vector3.UP * 2.4)
	await _until_fallen(leech, MoveCommand.new())
	_check(_ways.has("stomp") and _runner.velocity.y > 5.0, "landing on a Leech destroys it and throws the runner up")
	_check(_progress.last_action == "Hollow Strike" and _progress.combo_score > 0, "it counts for the combo")
	await _step(MoveCommand.new(), 60)

	var gazer := _stand_in(Kind.GAZER, spot + Vector3.UP * HollowMind.HOVER)
	await _place(spot + Vector3(-4.4, 0.1, 0))
	await _step(_input(Vector3.RIGHT), 12)
	var dash := _input(Vector3.RIGHT)
	dash.dash = true
	await _step(dash, 1)
	await _until_fallen(gazer, _input(Vector3.RIGHT))
	_check(_ways.has("dash") and _hurts == 0, "a dash goes straight through a Gazer")
	_check(_runner.dash_cooldown_left < 0.2, "and the next dash is ready right away")

	leech = _stand_in(Kind.LEECH, spot)
	await _place(spot + Vector3(-8.5, 0.1, 0))
	await _step(_input(Vector3.RIGHT, true), 40)
	var slide := _input(Vector3.RIGHT, true)
	slide.slide = true
	await _until_fallen(leech, slide)
	_check(_ways.has("slide") and _hurts == 0, "a slide sweeps a Leech away")

	leech = _stand_in(Kind.LEECH, spot)
	await _place(spot + Vector3(-2.6, 0.1, 0))
	var stamina := _runner.stamina.ratio()
	for i in 60:
		await _step(_input(Vector3.RIGHT), 1)
		if _hurts > 0:
			break
	_check(_hurts == 1 and _defense.foes.has(leech.id), "walking into one hurts and leaves it standing")
	_check(_runner.stamina.ratio() < stamina - 0.3 and _runner.velocity.x < -3.0, "the runner loses stamina and is pushed away")
	await _step(MoveCommand.new(), 30)

	# Left alone, a Leech goes after somebody who comes too close.
	_defense._clear_foes()
	leech = _stand_in(Kind.LEECH, spot)
	leech.rest = 0.0
	await _place(spot + Vector3(-2.7, 0.1, 0))
	_defense._safe = 0.0
	for i in 150:
		await _step(MoveCommand.new(), 1)
		if _hurts > 1:
			break
	_check(_hurts == 2, "a Leech leaps at a runner who stands still")
	_quiet_down()

func _test_touch() -> void:
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(4.4, 1.0), 0.2))
	await _step(MoveCommand.new(), 20)
	_check(_runner.interactions.current == _game.valley.wellspring.target and _game.hud._prompt_label.text == "Wake the well", "the well can be woken with E")
	_key(KEY_E)
	await _step(MoveCommand.new(), 5)
	_check(_defense.stage == Stage.WAKING and _game.hud.page.is_empty() and not paused, "touching it starts the attack without opening a page")
	_check(not _game.valley.wellspring.target.enabled, "the well can only be touched once")
	await _step(MoveCommand.new(), 220)
	_check(_defense.stage == Stage.WAVE and _defense.wave == 1 and _defense.crystals_left() == 1, "the first wave comes out of one crystal")
	_check(_defense.life > 0.55, "the well holds more Essence than before")
	_check(not _progress.can_ascend() and _game.hud.attack._markers.size() == 1, "the screen points at the crystal")
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(-16, 4), 0.2))
	for i in 1500:
		await _step(MoveCommand.new(), 1)
		if _defense.foes.values().any(func(foe: IslandDefense.Foe) -> bool: return foe.mood == Mood.DRINKING):
			break
	var full := _defense.life
	await _step(MoveCommand.new(), 120)
	_check(not _defense.foes.is_empty() and _defense.life < full - 0.003, "the Hollow walk to the well and drink from it")

## Plays the whole attack with climbs, jumps and a dash for the Herald.
func _test_defense() -> void:
	_ways.clear()
	var xp: int = _progress.attribute("mastery").level
	var waves := {}
	var crystals := 0
	var herald := false
	var broken := [0]
	_defense.crystal_fell.connect(func(_mine: bool) -> void: broken[0] += 1)
	var until := Engine.get_physics_frames() + 60 * 400
	while _defense.fighting() and Engine.get_physics_frames() < until:
		waves[_defense.wave] = maxi(int(waves.get(_defense.wave, 0)), _defense.crystals_left())
		if _defense.stage != Stage.WAVE:
			await _step(MoveCommand.new(), 20)
		elif _defense.crystals_left() > 0:
			var stone := _nearest_crystal()
			await _climb(stone)
			crystals += int(_defense.standing >> stone & 1 == 0)
		elif _defense.herald() != null:
			herald = true
			await _face_the_herald()
		else:
			await _hunt()
	_check(waves.get(1) == 1 and waves.get(2) == 2 and waves.get(3) == 3, "three waves come out of one, two and three crystals")
	_check(broken[0] == 6 and crystals >= 6, "every crystal breaks at a touch")
	_check(herald and _ways.get("dash", 0) >= 3, "the Herald comes last and takes three hits")
	_check(_defense.stage == Stage.SAVED and _defense.foes.is_empty(), "Wellspring is saved (%s, hurt %d times)" % [_ways, _hurts])
	_check(_progress.defended == 1 and _progress.attribute("mastery").level > xp, "the runner is rewarded for it")
	await _step(MoveCommand.new(), 5)
	_check("Wellspring lives" in _labels(_game.hud.attack) and "+80 Mastery XP" in _labels(_game.hud.attack), "the screen says so")
	await _step(MoveCommand.new(), 480)
	_check(_defense.stage == Stage.QUIET and _defense.healed and _defense.life == 1.0 and _defense.level == 2, "all color returns to the island")
	_check(_game.valley.mood.gloom == 0.0 and not _game.hud.attack._card.visible, "and the sky clears up")

func _test_words_after() -> void:
	await _speak_to(_game.journey.guide.target)
	_check("You held it" in _said(), "Tharser saw it")
	await _answer("They came for me?")
	_check("one of us is born" in _said() and _progress.story.has("hollow_hunt"), "he knows where the Hollow go")
	await _answer("Then what about my home?")
	_check("Time stands still" in _said(), "home is safe for as long as time stands still there")
	await _answer("I will be")
	await _speak_to(_game.journey.guide.target)
	await _answer("Take me back to Willow Run")
	await _step(MoveCommand.new(), 90)
	await _speak("Finn")
	_check("green again" in _said(), "Finn puts the island back on the map")
	_key(KEY_ESCAPE)
	await _wait(3)
	await _speak("Owen")
	await _answer("Wellspring is green again")
	_check("Thank you" in _said(), "Owen says thank you")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_guardian() -> void:
	for id: String in Echoes.LIST:
		_progress.remember(id)
	var suns := ExpansionLayout.tokens().keys()
	for i in 14:
		_progress.collect(suns[i])
	for id: String in ["speed", "precision"]:
		_progress.finish_challenge(id, 60.0, "bronze")
	await _step(MoveCommand.new(), 5)
	_check(_progress.phase == 3 and not _progress.has_skill("levitation"), "an initiate cannot levitate yet")
	await _step(MoveCommand.new(), 520)
	_progress.finish_challenge("freestyle", 900.0, "bronze", true)
	await _step(MoveCommand.new(), 5)
	_check(_progress.phase == 4 and _progress.has_skill("levitation"), "whoever keeps Wellspring alive can become an Astral Guardian")
	_check("Levitation" in _labels(_game.hud._banner), "the banner names the new ability")
	await _step(MoveCommand.new(), 520)
	var falls: Array[float] = []
	for holding: bool in [false, true]:
		await _place(ExpansionLayout.ground(ExpansionLayout.OLD_PATH[0], 6.0))
		var seconds := 0.0
		var command := MoveCommand.new()
		command.holding_jump = holding
		for i in 400:
			await _step(command, 1)
			seconds += STEP
			if _runner.is_on_floor():
				break
		falls.append(seconds)
	_check(falls[1] > falls[0] + 1.0 and falls[1] < falls[0] + 2.0, "holding Space holds the runner in the air for a moment (%.1f instead of %.1f seconds)" % [falls[1], falls[0]])
	await _speak_to(_game.journey.guide.target)
	_check("Guardian" in _said(), "Tharser speaks to a guardian")
	_key(KEY_ESCAPE)
	await _wait(3)
	_key(KEY_P)
	await _wait(3)
	await _open_tab("Training")
	_check("Levitation" in _button_texts(), "the Field guide lists Levitation")
	await _open_tab("Echoes")
	await _answer("Where they go")
	_check(Echoes.LIST["hollow_hunt"][1] in _labels(_game.hud._body), "and what Tharser said about the Hollow")
	await _wait(4)
	_check(_game.hud._modal_panel.size.y < root.get_visible_rect().size.y, "all echoes fit on the screen")
	_key(KEY_ESCAPE)
	await _wait(3)

func _test_losing() -> void:
	_game.journey.travel(TutorialJourney.WELL)
	await _step(MoveCommand.new(), 90)
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(4.4, 1.0), 0.2))
	await _step(MoveCommand.new(), 20)
	_check(_game.hud._prompt_label.text == "Call the Hollow back", "a well that is safe can call them back")
	_key(KEY_E)
	await _step(MoveCommand.new(), 220)
	_check(_defense.stage == Stage.WAVE and _defense.level == 2, "and every time they are a little stronger")
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(-12, 12), 0.2))
	_defense.life = 0.05
	var waited := 0
	while _defense.stage == Stage.WAVE and waited < 60 * 60:
		await _step(MoveCommand.new(), 10)
		waited += 10
	_check(_defense.stage == Stage.LOST and _defense.foes.is_empty() and _defense.crystals_left() == 0, "without help the well runs dry")
	_check(_progress.defended == 1, "that earns nothing")
	await _step(MoveCommand.new(), 90)
	_check(_toward(ExpansionLayout.ground(Wellspring.ARRIVAL)).length() < 1.5 and _runner.is_on_floor(), "Tharser brings the runner back to the rift")
	await _step(MoveCommand.new(), 240)
	_check(_defense.stage == Stage.QUIET and _game.valley.wellspring.target.enabled, "and the well can be touched again")

## Everybody gets a place of their own, and a bigger group more to do.
func _test_group() -> void:
	_quiet_down()
	for i in 7:
		_defense.mind.emerge(Kind.LEECH, 0)
	var closest := PI
	for foe: IslandDefense.Foe in _defense.foes.values():
		for other: IslandDefense.Foe in _defense.foes.values():
			if other != foe:
				closest = minf(closest, absf(angle_difference(foe.seat, other.seat)))
	_check(closest * HollowMind.SEAT > 0.25, "seven Leeches from one crystal do not sit on top of each other (%.2f m)" % (closest * HollowMind.SEAT))
	var well := ExpansionLayout.ground(Wellspring.WELL)
	var before: Callable = _defense.others
	var found := []
	for friends: int in [0, 1, 2, 4, 9]:
		_defense.others = func() -> Array:
			var places := []
			for i in friends:
				places.append(well + Vector3(i, 0, 5))
			return places
		_runner.place_at(well + Vector3(3, 0.6, 0), 0.0)
		_defense.level = 1
		_defense._begin_wave(1)
		found.append(_defense.crystals_left())
	_check(found == [1, 1, 2, 3, 3], "a bigger group has more crystals to break (%s)" % [found])
	_defense.others = before
	_quiet_down()

## Another game shows the same attack from the reports of this one.
func _test_reports_of_the_attack() -> void:
	var isle := Wellspring.new()
	root.add_child(isle)
	isle.build()
	var other := IslandDefense.new()
	root.add_child(other)
	var stranger := (preload("res://scenes/runner.tscn").instantiate()) as SunskipRunner
	stranger.automatic_simulation = false
	root.add_child(stranger)
	stranger.place_at(ExpansionLayout.ground(Wellspring.WELL + Vector2(0, 9), 0.3), 0.0)
	other.setup(stranger, isle, 0)
	other.lead(false, 0)
	_check(other.foes.is_empty() and not other.leading, "a game that follows starts with an empty island")

	_defense.level = 3
	_defense._begin_wave(2)
	_defense.life = 0.55
	_defense.mind.emerge(Kind.LEECH, 1)
	_defense.mind.emerge(Kind.GAZER, 2)
	await _step(MoveCommand.new(), 30)
	var report := _defense.report()
	other.take_report(report)
	_check(report.size() == IslandDefense.HEADER + _defense.foes.size() * IslandDefense.ENTRY, "a report takes %d bytes for %d of them" % [report.size(), _defense.foes.size()])
	_check(other.stage == Stage.WAVE and other.wave == 2 and other.standing == _defense.standing and absf(other.life - _defense.life) < 0.001 and other.level == 3, "stage, wave, crystals and Essence arrive")
	var gap := 0.0
	for id: int in _defense.foes:
		gap = maxf(gap, other.foes[id].goal.distance_to(_defense.foes[id].place) if other.foes.has(id) else INF)
		gap = maxf(gap, absf(angle_difference(other.foes[id].yaw, _defense.foes[id].yaw)) - 0.11 if other.foes.has(id) else INF)
	_check(gap < 0.02, "so does everybody's place")

	var asked: Array[PackedByteArray] = []
	other.asked.connect(func(request: PackedByteArray) -> void: asked.append(request))
	var prey: IslandDefense.Foe = _defense.foes.values()[0]
	other._hit(other.foes[prey.id], "stomp")
	_check(asked.size() == 1 and other.foes[prey.id].doomed > 0.0 and _defense.foes.has(prey.id), "a hit there disappears at once, and is reported")
	_defense.take_request(asked[0], prey.place + Vector3(30, 0, 0))
	_check(_defense.foes.has(prey.id), "nobody hits anything from the other side of the island")
	_defense.take_request(asked[0], prey.place)
	_check(not _defense.foes.has(prey.id), "a hit from close by counts")
	_defense.take_request(asked[0], prey.place)
	other._break_crystal(1)
	_defense.take_request(asked[1], Wellspring.perch(1))
	_check(_defense.standing >> 1 & 1 == 0, "crystals can be broken from the other game too")
	other.take_report(_defense.report())
	_check(other.foes.size() == _defense.foes.size() and other.standing == _defense.standing, "both games agree again")
	var before := other.report()
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1, 2, 3]), report.slice(0, 20)]:
		other.take_report(junk)
	var wrong := report.duplicate()
	wrong[2] = 99
	other.take_report(wrong)
	for junk: PackedByteArray in [PackedByteArray(), PackedByteArray([1]), PackedByteArray([2, 200]), PackedByteArray([77])]:
		_defense.take_request(junk, Vector3.ZERO)
	_check(other.report().slice(2) == before.slice(2), "nonsense changes nothing")

	# When the host leaves in the middle of a fight, it goes on here.
	other.lead(true, 0)
	await _step(MoveCommand.new(), 60)
	_check(other.leading and other.stage == Stage.WAVE and other.foes.size() > 0, "whoever stays behind can finish the fight alone")
	for thing: Node in [other, isle, stranger]:
		thing.queue_free()
	_quiet_down()
	await _step(MoveCommand.new(), 5)

func _test_memory() -> void:
	var path := "user://hollow-test-%d.json" % Time.get_ticks_usec()
	_progress._path = path
	_progress._schedule_save()
	_check(_progress.save_now(), "the saved island is written down")
	var probe := ParkourProgress.new()
	_game.add_child(probe)
	probe.configure(_runner, path)
	_check(probe.defended == 1 and probe.has_skill("levitation"), "and still saved after a restart")
	probe._apply_state({"version": 1, "defended": -5, "phase": 2})
	_check(probe.defended == 0, "nonsense in a save does no harm")
	probe.queue_free()
	for file in [path, path + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	_progress._path = ""
	_game.hud.developer_tools = true
	_game.hud.page = "reset"
	_game._reset_progress()
	_check(_progress.defended == 0 and _defense.healed and _defense.level == 1 and _defense.life == 1.0, "starting over gives back an island that nobody has found")
	_game.hud.developer_tools = false
	_game.resume()
	await _wait(3)

# --- Helpers ---

## Ends a fight without a winner.
func _quiet_down() -> void:
	_defense._clear_foes()
	_defense._set_crystals(0)
	_defense._change_stage(Stage.QUIET)
	_defense.life = 1.0 if _defense.healed else IslandDefense.RESTING
	_hurts = 0
	_ways.clear()

## One of them that stays where it is put.
func _stand_in(kind: Kind, at: Vector3) -> IslandDefense.Foe:
	_defense._clear_foes()
	var foe := _defense.add(kind, at)
	foe.mood = Mood.DRINKING if kind == Kind.LEECH else Mood.CALLING
	foe.rest = 60.0
	return foe

func _until_fallen(foe: IslandDefense.Foe, command: MoveCommand) -> void:
	for i in 90:
		foe.place = foe.goal
		await _step(command, 1)
		if not _defense.foes.has(foe.id):
			return

func _foothold(stone: int, index: int) -> Vector3:
	var at: Vector3 = Wellspring._frame(stone) * (CLIMBS[stone][index] as Vector3)
	if CLIMBS[stone][index].y == 0.0:
		at.y = Wellspring.floor_at(Vector2(at.x, at.z))
	return at

func _climb(stone: int) -> void:
	await _place(_foothold(stone, 1) + Vector3.UP * 0.1)
	for k in range(2, CLIMBS[stone].size()):
		await _leap(_foothold(stone, k))
	await _go(Wellspring.perch(stone), 0.5)

func _nearest_crystal() -> int:
	var best := -1
	for i in Wellspring.PERCHES.size():
		if _defense.standing >> i & 1 == 1 and (best < 0 or _toward(Wellspring.perch(i)).length() < _toward(Wellspring.perch(best)).length()):
			best = i
	return best

## Jumps on the nearest of them, wherever it is by then.
func _hunt() -> void:
	var prey: IslandDefense.Foe = null
	for foe: IslandDefense.Foe in _defense.foes.values():
		if prey == null or _toward(foe.place).length() < _toward(prey.place).length():
			prey = foe
	if prey == null:
		await _step(MoveCommand.new(), 5)
		return
	if not _defense.on_island(_runner.global_position) or _toward(prey.place).length() > 12.0:
		await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(7.5, 2.0), 0.2))
	for i in 240:
		if not _defense.foes.has(prey.id):
			return
		var away := _toward(prey.middle())
		var command := _input(away.normalized() if away.length() > 0.2 else Vector3.ZERO)
		if _runner.is_on_floor():
			command.jump = away.length() < 3.0 and away.length() > 1.7 and _runner.ground_speed > 3.0
			if away.length() <= 1.7:
				command.direction = -command.direction
		else:
			var miss := away - _runner.velocity * Vector3(1, 0, 1) * _air_time(maxf(0.05, _runner.global_position.y - prey.middle().y - 0.4))
			command.direction = miss.normalized() if miss.length() > 0.2 else Vector3.ZERO
		await _step(command, 1)

## Waits until it drinks and dashes through the middle of it.
func _face_the_herald() -> void:
	var herald := _defense.herald()
	if herald.mood != Mood.DRINKING:
		await _step(MoveCommand.new(), 10)
		return
	await _place(ExpansionLayout.ground(Wellspring.WELL + Vector2(6.8, 1.6), 0.2))
	for i in 60:
		var command := _input(_toward(herald.place).normalized())
		command.dash = _toward(herald.place).length() < 3.6
		await _step(command, 1)
		if _defense.herald() != herald or herald.mood != Mood.DRINKING:
			break
	await _step(MoveCommand.new(), 20)

func _choices() -> Array:
	return _game.hud._body.find_children("*", "Button", true, false).map(func(button: Button) -> String: return button.text)

func _button_texts() -> String:
	return "\n".join(PackedStringArray(_choices()))
