extends "res://tools/update_12_test.gd"
## The story that connects everything: the evening in your room, why Tharser
## sends you to the wizard, the pieces that come home, and the people who talk
## about what you did.

var _opening: OpeningJourney
var _story: Chronicle
var _home: Homecoming

func _run() -> void:
	_save_path = "user://update_14_test.json"
	_forget()
	_test_chronicle()
	_test_saves()
	_test_words()
	await _begin_game()
	_missions = _game.missions
	_journey = _game.journey
	_opening = _game.opening
	_story = _progress.chronicle
	_home = _game.valley.homecoming
	_missions.dice.seed = 5
	await _test_opening()
	await _test_offer()
	await _test_arrival()
	await _test_plan()
	await _test_sending()
	await _test_old_man()
	await _test_pieces()
	await _test_homecoming()
	await _test_people()
	await _test_owen()
	await _test_field_guide()
	await _test_again_later()
	await _test_saved_story()
	print("SUNSKIP 1.4 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

# --- What is remembered, without a world ---

func _test_chronicle() -> void:
	var story := Chronicle.new()
	_check(story.tell("home") and not story.tell("home") and story.has("home"), "a moment comes once")
	for i in 12:
		story.note("mission", {"level": i + 1, "land": "pines", "stars": 1})
	story.note("nonsense")
	_check(story.deeds.size() == Chronicle.KEPT and story.count == 12 and int(story.deeds[-1].level) == 12, "the last few deeds are kept")
	var everything := func(_deed: Dictionary) -> bool: return true
	_check(int(story.news_for("Finn", everything).level) == 12, "the newest is the news")
	story.hear("Finn")
	_check(story.news_for("Finn", everything).is_empty() and not story.news_for("Owen", everything).is_empty(), "and is only news once, for each of them")
	for i in 25:
		story.bring_home("dusk")
	_check(story.pieces.size() == Chronicle.PIECES and Homecoming.PLACES.size() == Chronicle.PIECES, "the sky has room for %d pieces" % Chronicle.PIECES)
	var copy := Chronicle.new()
	copy.restore(JSON.parse_string(JSON.stringify(story.snapshot())), 25)
	_check(copy.snapshot().hash() == JSON.parse_string(JSON.stringify(story.snapshot())).hash() or copy.deeds.size() == story.deeds.size() and copy.count == story.count and copy.pieces == story.pieces and copy.told == story.told, "a save keeps all of it")
	copy.restore({"told": [4, "x".repeat(99)], "deeds": ["a", {"id": "mission", "n": -4, "land": "moon"}, {"id": 9}], "count": "many", "heard": [1], "last_memory": -3, "pieces": ["moon", 5]}, 2)
	_check(copy.told.is_empty() and copy.deeds.is_empty() and copy.count == 0 and copy.last_memory == 0 and copy.pieces.size() == 2, "a damaged save does no harm")
	story.practice = true
	story.note("magic")
	story.tell("sent")
	story.bring_home("dusk")
	_check(story.count == 12 and not story.has("sent"), "trying things out leaves no trace")

func _test_saves() -> void:
	var progress := ParkourProgress.new()
	progress._apply_state({})
	_check(progress.is_fresh() and not progress.can_fight(), "a new save begins in the bedroom")
	progress._apply_state({"version": 1, "collected": ["sun-a"], "lessons": ["steps"], "met_guide": true})
	_check(not progress.is_fresh() and progress.chronicle.pieces.is_empty(), "somebody who was already on the way just goes on")
	progress._apply_state({"version": 1, "met_guide": true, "lessons": TutorialJourney.LESSONS.keys(), "missions": {"level": 5, "done": 4, "stars": 9}})
	_check(progress.can_fight() and progress.chronicle.pieces.size() == 4, "earlier missions brought a piece home as well")
	progress.free()

func _test_words() -> void:
	var silent := PackedStringArray()
	var longest := 0
	for who: String in ["Finn", "Marcus", "Owen", "Tharser"]:
		for land: String in MissionPlan.LANDS:
			for goal in 3:
				for number in 3:
					var words := VillageNews.line(who, {"id": "mission", "n": number, "land": land, "goal": goal, "stars": 1 + number, "falls": number * 4, "hits": number})
					if words.is_empty() or "%" in words:
						silent.append("%s %s" % [who, land])
					longest = maxi(longest, words.length())
		for id: String in Chronicle.DEEDS:
			var line := VillageNews.line(who, {"id": id, "n": 1, "level": 5, "count": 17, "title": "Six Stone Steps", "rating": "gold", "land": "dusk"})
			longest = maxi(longest, line.length())
			if "%" in line:
				silent.append("%s %s" % [who, id])
	_check(silent.is_empty(), "everybody has something to say about every mission %s" % silent)
	_check(longest < 330, "and nobody makes a speech (%d letters)" % longest)
	var lines := {}
	for land: String in MissionPlan.LANDS:
		for line: String in LandMemory.LIST[land]:
			lines[line] = true
	_check(lines.size() == 15, "fifteen lands remember something else each")
	var crowded := []
	for i in Homecoming.PLACES.size():
		var spot: Vector4 = Homecoming.PLACES[i]
		for isle in ValleyGround.isles():
			if isle.margin(Vector2(spot.x, spot.y)) > -spot.w - (40.0 if isle.id in ["willow", "forest", "ridge", "dawn", "gale", "wellspring", "anchor"] else 8.0):
				crowded.append([i, isle.id])
	_check(crowded.is_empty(), "the pieces keep clear of every island %s" % str(crowded))

# --- The evening ---

func _test_opening() -> void:
	_check(_opening.wanted() and not _opening.active(), "nothing begins by itself")
	_game.hud.online.at_title = true
	_game._play()
	_check(_opening.scene == "born" and not _game.hud.online.at_title and _game.session.alone, "Play alone begins with the story")
	_check(_journey.place == HomeLayout.ID and _game.valley.room.visible and not _game.valley.homecoming.visible, "in your own room")
	_check(_game.hud.narrator.is_visible_in_tree() and not _runner.local_input.enabled, "a voice tells how it was")
	for i in 40:
		if _opening.scene != "born":
			break
		_key(KEY_E)
		await _step(MoveCommand.new(), 40)
	_check(_opening.scene == "room" and _runner.local_input.enabled, "then you can walk")
	await _step(MoveCommand.new(), 20)
	_check(_runner.is_on_floor() and absf(_runner.global_position.y - HomeLayout.LIFT) < 0.2, "on a real floor")
	for way: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
		await _place(HomeLayout.at(Vector2(0.2, 1.2), 0.05))
		var command := MoveCommand.new()
		command.direction = way
		command.sprint = true
		await _step(command, 150)
		var at := _runner.global_position - HomeLayout.at(Vector2.ZERO)
		if absf(at.x) > HomeLayout.HALF.x or absf(at.z) > HomeLayout.HALF.y or at.y < -0.1:
			_check(false, "nobody walks through the wall %s" % at)
	_check(true, "nobody walks through the walls")
	var room := _game.valley.room
	for id: String in ["mirror", "letters", "medals", "window"]:
		_game._open_interaction(room.targets[id])
		await _wait(3)
		if _said().length() < 40 or paused or not _fits_screen():
			_check(false, "there is something to see at the " + id)
		_key(KEY_E)
		await _wait(3)
	_check(_opening.looked.size() == 4 and _game.hud.page.is_empty(), "there are four things to look at")
	_check(room.flow == 1.0 and not room.rift.visible, "it is an ordinary evening")
	await _until_true(func() -> bool: return _opening.scene == "rift", 400)
	_check(_opening.scene == "rift" and not _runner.local_input.enabled, "until it is not")
	await _until_true(func() -> bool: return room.flow == 0.0, 300)
	_check(room.flow == 0.0 and room._dust.speed_scale == 0.0, "the clock stops, and the dust hangs still")
	await _until_true(func() -> bool: return room.rift.visible, 500)
	_check(room.rift.visible, "a crack opens")
	await _until_true(func() -> bool: return _opening.scene == "talk", 1200)
	_check(_opening.guide.global_position.distance_to(HomeLayout.at(HomeLayout.STRANGER, 0.02)) < 0.2, "and somebody has stepped out of it")

func _test_offer() -> void:
	_check(_game.hud.page == "dialogue" and "You and I are the same" in _said(), "he speaks first")
	await _answer("What happened to the clock?")
	await _answer("Who are you?")
	_check("Tharser" in _said() and "UPPER" in _said(), "he says who he is")
	await _answer("I must be dreaming")
	await _answer("What do you want from me?")
	_check("this exact moment" in _said(), "he offers a choice")
	await _answer("What if I say no?")
	_check("the clock goes on" in _said(), "it is a real one")
	await _answer("Give me a moment")
	_check(_opening.scene == "talk" and _runner.local_input.enabled, "he can wait")
	_game._open_interaction(_opening.guide.target)
	await _wait(3)
	await _answer("I'm in.")
	_check(_opening.scene == "leave", "yes is enough")
	await _until_true(func() -> bool: return _opening.scene == "arrive", 900)
	_check(_opening.scene == "arrive" and _journey.place == TutorialJourney.HOME and not _game.valley.room.visible and not _game.session.alone, "through the rift lies Willow Run")

func _test_arrival() -> void:
	await _until_true(func() -> bool: return not _opening.active(), 900)
	_check(not _opening.active() and _runner.local_input.enabled and _opening.guide == null, "and the story is yours")
	_check(_story.has("home") and _story.has("chosen") and not _opening.wanted(), "it happens once")
	_check(_runner.is_on_floor() and _runner.global_position.distance_to(_game.valley.spawn_point.global_position) < 2.0, "the first steps are on the plaza")

# --- Reasons ---

func _ask_tharser() -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	await _place(_beside_guide())
	_key(KEY_E)
	await _wait(3)

func _test_plan() -> void:
	await _ask_tharser()
	_check("The first crossing" in _said() and _progress.met_guide, "Tharser goes on where he stopped")
	await _answer("What do you want me to do?")
	_check("Dawn Isle first" in _said() and "cannot teach you" in _said(), "and has a plan")
	await _answer("Who?")
	_check(_said() == "First the feet.", "he does not say everything at once")
	await _answer("Not now")

func _test_sending() -> void:
	var noted := [0]
	_story.noted.connect(func(_deed: Dictionary) -> void: noted[0] += 1)
	for id: String in TutorialJourney.LESSONS:
		_progress.learn(id)
	_journey.finished.emit()
	_check(noted[0] == 1 and _story.deeds[-1].id == "school", "the lessons get around")
	await _place(ExpansionLayout.ground(BeyondLayout.DOORSTEP, 0.1))
	await _step(MoveCommand.new(), 240)
	_check(not _magic.rift_open, "no rift opens before anybody has asked for it")
	_check(not _journey.desk.is_open(), "and there are no missions for empty hands")
	await _ask_tharser()
	_check("without magic you cannot end them" in _said(), "Tharser says why moving is not enough")
	_check(not _button_texts().contains("mission"), "he does not offer a mission")
	await _answer("Then teach me magic")
	_check("violet rift" in _said() and _story.has("sent"), "he knows somebody who can teach it")
	await _answer("Why do you not go yourself?")
	_check("answered it wrong" in _said(), "and why he does not come along")
	await _answer("What should I say to him?")
	await _answer("I will find him")
	await _place(ExpansionLayout.ground(BeyondLayout.DOORSTEP, 0.1))
	await _until_true(func() -> bool: return _magic.rift_open, 900)
	_check(_magic.rift_open, "now the violet rift opens beside Owen")
	await _step(MoveCommand.new(), 240)
	await _ask_tharser()
	_check("waiting for you" in _said() and not _button_texts().contains("Wellspring"), "Tharser sends you on")
	_check(_fits_screen(), "and all of it fits on the screen")
	var suns := ExpansionLayout.tokens().keys()
	for i in 3:
		_progress.collect(suns[i])
	_game.resume()
	await _step(MoveCommand.new(), 900)
	_check(_progress.phase == 2 and not _journey.destinations().has(TutorialJourney.WELL), "with an awakened mark but no magic there is no way to Wellspring yet")
	await _ask_tharser()
	await _answer("What happened in the east?")
	_check("empty hands" in _said(), "and Tharser says why")
	_game.resume()

func _test_old_man() -> void:
	_magic.arrive()
	_journey.place = BeyondLayout.ID
	_game._enter_island(BeyondLayout.ID)
	await _at_wizard()
	_key(KEY_E)
	await _wait(3)
	_check("The red one sent you" in _said(), "the wizard knows who sent you")
	await _answer("He says that you can teach me magic")
	_check(_said().begins_with("You believe you have come here to learn magic."), "then he says what he always says")
	await _answer("Not now")
	_road.talk()
	await _wait(3)
	_check(_said().begins_with("You believe you have come here"), "the greeting comes once")
	_game.resume()
	_road.awaken()
	await _until_true(func() -> bool: return _road.clock > 0.5, 100)
	_road.skip()
	await _wait(4)
	_check(_magic.awakened and _story.deeds[-1].id == "magic", "magic wakes up, and the village will hear about it")
	_game.resume()
	await _wait(4)
	_check(_magic.explained, "he explains what woke up")
	_game.resume()
	await _wait(4)
	_road.talk()
	await _wait(3)
	_check(_fits_screen(), "his answers fit on the screen")
	await _answer("What did Tharser answer wrong?")
	_check("win" in _said(), "he tells what Tharser said")
	await _answer("What should he have said?")
	_check("never asked you anything" in _said(), "and what he likes better")
	_game.resume()
	_journey.place = TutorialJourney.HOME
	_game._enter_island(TutorialJourney.HOME)

func _test_pieces() -> void:
	await _ask_tharser()
	_check("Show me your hands" in _said() and not _story.has("pieces"), "Tharser wants to see it")
	await _answer("Tell me")
	_check("finds its way home" in _said() and _story.has("pieces"), "now he tells what the missions are for")
	await _answer("Who broke it?")
	_check("Owen" in _said(), "one question he can not answer")
	await _answer("Do you have a mission for me?")
	_check("Mission 1" in _said() and _missions.offer != null, "and the first piece is waiting")
	await _answer("Not now")
	_check(_journey.destinations().has(TutorialJourney.WELL), "Wellspring is open too")
	await _ask_tharser()
	_check(_button_texts().contains("Take me to Wellspring"), "he takes you there")
	_game.resume()

func _finish_mission(at_level: int, number: int) -> void:
	var before := _progress.missions_done
	_missions.prepare(at_level, number)
	_missions.begin()
	await _until_true(func() -> bool: return _missions.inside and not _journey.travelling, 1500)
	_runner.place_at(_missions.plan.anchor + Vector3(0.0, 0.2, 2.5), 0.0)
	await _step(MoveCommand.new(), 20)
	_missions._set_crystals(0)
	_missions.beaten = true
	_missions._finish()
	await _wait(3)
	_check(_progress.missions_done == before + 1, "mission %d is done" % at_level)

func _test_homecoming() -> void:
	_check(_home.count() == 0, "the sky around Willow Run is empty")
	var heard := []
	_home.came_home.connect(func(land: String, way: String) -> void: heard.append([land, way]))
	await _finish_mission(1, 77)
	var land := _missions.plan.land
	var memory := LandMemory.of(_missions.plan)
	await _until_true(func() -> bool: return _game.hud.page == "dialogue", 400)
	_check("The anchor remembers " + memory in _said(), "the anchor remembers something")
	_check(_fits_screen(), "that fits on the screen as well")
	_check(_story.pieces == [land] and _home.count() == 0, "the piece is on its way")
	await _answer("Back to Tharser")
	await _until_true(func() -> bool: return _journey.place == TutorialJourney.HOME and not _journey.travelling, 900)
	await _step(MoveCommand.new(), 200)
	_check(_home.count() == 1 and heard.size() == 1 and heard[0][0] == land, "back home it comes gliding in (%s)" % str(heard))
	_check("comes home" in _game.hud._telemetry._notice_text.text, "the screen says where to look")
	var spot: Vector4 = Homecoming.PLACES[0]
	var place := Vector3(spot.x, spot.z, spot.y)
	var far := _home._islets[0].global_position.distance_to(place)
	await _step(MoveCommand.new(), 1000)
	_check(far > 20.0 and _home._islets[0].global_position.distance_to(place) < 1.5, "from far away to its own place (%.0f m)" % far)
	_check(_home.find_children("*", "CollisionShape3D", true, false).is_empty(), "nobody can walk on it")

# --- The people ---

func _visit(who: String) -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	await _speak(who)

func _test_people() -> void:
	await _ask_tharser()
	_check(_said() == VillageNews.line("Tharser", _story.deeds[-1]), "Tharser talks about the mission")
	await _visit("Marcus")
	_check(_said() == VillageNews.line("Marcus", _story.deeds[-1]), "Marcus does too")
	await _answer("Show me my training")
	_check(_game.hud.page == "training", "and his training is one step further")
	await _visit("Marcus")
	_check(_game.hud.page == "training", "the next time it comes at once")
	await _visit("Finn")
	if "glowing" in _said():
		await _visit("Finn")
	_check(_said() == VillageNews.line("Finn", _story.deeds[-1]), "Finn saw it in the sky")
	await _visit("Finn")
	_check("Stonebridge" in _said(), "after that he is a guide again")
	_story.note("trial", {"title": "Stonebridge Speed Run", "rating": "gold"})
	await _visit("Marcus")
	_check("Gold on the Stonebridge Speed Run" in _said(), "a medal is news for Marcus")
	_story.note("gave_up", {"level": 2})
	await _visit("Marcus")
	_check("turned around" in _said(), "and so is a mission that was left")

func _test_owen() -> void:
	var owen := _game.valley.resident("Owen")
	await _visit("Owen")
	_check(_said() == VillageNews.line("Owen", _story.deeds.filter(func(deed: Dictionary) -> bool: return not VillageNews.line("Owen", deed).is_empty())[-1]), "Owen has seen the piece")
	_check(_fits_screen(), "his answers fit on the screen")
	await _answer("You want to say something")
	_check("the birds left" in _said() and _progress.story.has("owen_birds"), "the first thing he remembers")
	await _answer("Leave him alone")
	await _visit("Owen")
	_check(_said().begins_with("Not now"), "then he has had enough")
	owen.turn_away(0.0)
	await _visit("Owen")
	_check(not _button_texts().contains("say something"), "he says no more until something else happens")
	var said := []
	for step: Array in [[1, "owen_crack"], [3, "owen_crack"], [5, "owen_north"], [8, "owen_lights"], [12, "owen_back"]]:
		_progress.missions_done = step[0]
		_story.note("mission", {"level": step[0], "land": "dusk", "goal": 0, "stars": 1})
		owen.turn_away(0.0)
		await _visit("Owen")
		if step[0] == 1:
			_check(not _button_texts().contains("say something"), "he takes his time")
			continue
		await _answer("You want to say something")
		said.append(_progress.story.has(step[1]))
		if step[1] == "owen_back":
			_check("They did not turn around" in _said(), "in the end somebody stood at the gate")
			await _answer("Who was it?")
			_check(_said().begins_with("..."), "but he does not say who")
	_check(said == [true, true, true, true], "every few pieces he lets go of a little more")
	owen.turn_away(0.0)
	_story.note("mission", {"level": 13, "land": "dusk", "goal": 0, "stars": 1})
	await _visit("Owen")
	_check(not _button_texts().contains("say something"), "that is all he knows")
	_game.resume()

func _test_field_guide() -> void:
	for id: String in Echoes.LIST:
		_progress.remember(id)
	_key(KEY_P)
	await _wait(3)
	await _open_tab("Echoes")
	_check("12 of 12" in _labels(_game.hud._body) and _fits_screen(), "twelve echoes fit in the Field guide")
	await _open_tab("Missions")
	_check("Pieces brought home" in _labels(_game.hud._body) and _fits_screen(), "it counts the pieces")
	_game.resume()

## Somebody who has played for a while can see the beginning after all.
func _test_again_later() -> void:
	var done := _progress.missions_done
	_game.hud.online.at_title = true
	_game._play()
	_check(not _opening.active() and _game.hud.page.is_empty(), "for them the game goes on where it was")
	_game._begin_story()
	await _step(MoveCommand.new(), 30)
	_check(_opening.scene == "born" and _journey.place == HomeLayout.ID, "but they can live through it again")
	_game._on_invitation()
	_opening.leave_out()
	await _step(MoveCommand.new(), 30)
	_check(not _opening.active() and _journey.place == TutorialJourney.HOME and _runner.is_on_floor(), "and leave whenever they want")
	_check(_progress.missions_done == done and _magic.awakened and _runner.local_input.enabled, "nothing is lost by it")

func _test_saved_story() -> void:
	# The missions that _test_owen made up never brought a piece.
	_progress.missions_done = 1
	_progress._schedule_save()
	_check(_progress.save_now(), "the story is saved")
	var copy := ParkourProgress.new()
	copy._path = _save_path
	copy._load()
	_check(copy.chronicle.has("sent") and copy.chronicle.has("pieces") and copy.chronicle.pieces == _story.pieces and copy.chronicle.count == _story.count, "and comes back")
	_check(copy.story.size() == Echoes.LIST.size() and not copy.is_fresh(), "with everything Owen said")
	copy.free()
