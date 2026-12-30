extends "res://tools/update_12_test.gd"
## 1.5: the thread of the story, the people who walk around, chapter VI
## "Fractured Truths" from Owen's lantern to the choice at the end, and
## questions that somebody types.

const STONES := preload("res://tools/stone_pilot.gd")
const RUNNER := preload("res://tools/night_pilot.gd")
## A save of somebody who has finished the first four chapters.
const FOUR_CHAPTERS := {"version": 1, "met_guide": true, "phase": 4, "defended": 1, "visited": ["willow", "dawn", "wellspring", "anchor"],
	"lessons": ["steps", "vault", "slide", "crouch", "gap"], "missions": {"level": 3, "done": 2, "stars": 5},
	"collected": ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "m", "n"],
	"story": ["wider_world", "owen_silent", "anchor", "finn_gate", "owen_gate", "tharser_gate", "hollow_hunt", "owen_birds"],
	"magic": {"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": 4, "xp": 0, "unlocked": ["fireball"]},
	"chronicle": {"told": ["home", "chosen", "sent", "pieces", "chapter_1", "chapter_2", "chapter_3", "chapter_4", "chapter_5"]}}

var _truth: TruthJourney
var _night: NightRun
var _owen: TrailNPC

func _run() -> void:
	_save_path = "user://update_15_test.json"
	_forget()
	_test_layout()
	await _begin_game()
	_missions = _game.missions
	_journey = _game.journey
	_truth = _game.truth
	_night = _truth.night
	_owen = _game.valley.resident("Owen")
	await _test_before_the_chapter()
	await _test_looking_for_owen()
	await _test_lantern()
	await _test_places()
	await _test_gate()
	await _test_evening()
	await _test_still()
	await _test_after()
	await _test_choice()
	await _test_reload()
	await _test_trying_out()
	print("SUNSKIP 1.5 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

# --- The last evening, without a world ---

func _test_layout() -> void:
	var lost := []
	for spot: Vector2 in NightLayout.CHECKPOINTS:
		if NightLayout.slab_at(spot) == null:
			lost.append(spot)
	_check(lost.is_empty(), "every place to come back to has ground below it %s" % str(lost))
	var silent := []
	for id: String in TruthTale.PAGES:
		for answer: Array in TruthTale.PAGES[id][1]:
			if not answer[1].begins_with("!") and not TruthTale.PAGES.has(answer[1]):
				silent.append(answer[1])
	_check(silent.is_empty(), "every answer in chapter VI leads somewhere %s" % str(silent))
	var longest := 0
	for id: String in TruthTale.PAGES:
		longest = maxi(longest, TruthTale.PAGES[id][0].length())
	_check(longest < 330, "and nobody makes a speech (%d letters)" % longest)
	_check(MemoryPlace.PLACES.values().all(func(place: Dictionary) -> bool: return Echoes.LIST.has(place.echo) and Echoes.LIST.has(place.old)), "every place has something for the Field guide")

# --- Looking for Owen ---

## Somewhere on the south side of the village, with the back to everything.
func _look_away() -> void:
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"south_end"], 0.1))
	_game.camera.face(Vector3.BACK)
	await _step(MoveCommand.new(), 40)

func _talk_to(who: TrailNPC) -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	await _place(who.global_position + Basis(Vector3.UP, who.rotation.y) * Vector3(0.0, 0.15, -1.4))
	await _step(MoveCommand.new(), 12)
	_game._open_interaction(who.target)
	await _wait(4)

func _test_before_the_chapter() -> void:
	_check(not _truth.begun() and _truth.post.is_empty(), "a new game knows nothing about chapter VI")
	_check(_game.valley.life.lantern.visible, "and Owen's lantern stands on his stall")
	_truth.places.vi_birds.raise.call_deferred()
	await _wait(2)
	_truth.let_go()
	_check(not _truth.places.vi_birds.is_raised, "nothing stays behind when the runner leaves")
	for place: MemoryPlace in _truth.places.values():
		if place.target.enabled:
			_check(false, "%s waits for the lantern" % place.id)
	_progress._apply_state(FOUR_CHAPTERS)
	_game.guide.refresh()
	_check(_game.guide.chapter.number == 6 and _game.guide.step.id == "lantern" and _truth.begun(), "after chapters III and IV it begins")

func _test_looking_for_owen() -> void:
	await _place(_owen.global_position + Vector3(-3.0, 0.2, 1.0))
	_game.camera.face((_owen.global_position - _runner.global_position) * Vector3(1, 0, 1))
	await _step(MoveCommand.new(), 60)
	_check(_truth.post.is_empty(), "nobody disappears in plain sight")
	await _talk_to(_owen)
	_check("old arch" in _said(), "at his stall he asks you to come north")
	_game.resume()
	await _look_away()
	_check(_truth.post == "arch" and _owen.global_position.distance_to(ExpansionLayout.ground(ExpansionLayout.OLD_ARCH)) < 4.0, "as soon as nobody looks he is on his way")
	_check(not _game.valley.life.lantern.visible and _truth._in_hand.is_visible_in_tree(), "with the lantern in his hand")
	_check(_game.guide.goal.distance_to(_owen.global_position) < 3.5, "and the sign shows where")

func _test_lantern() -> void:
	await _talk_to(_owen)
	_check("Today is tomorrow" in _said(), "he finally wants to tell somebody")
	for choice: String in ["I am listening", "I believe you", "How can I see it?"]:
		await _answer(choice)
	_check("I do not put oil in it" in _said(), "then he holds out his lantern")
	await _answer("Take the lantern")
	_check(_truth.carries() and _progress.chronicle.has("vi_lantern") and _truth._on_hip.is_visible_in_tree() and not _truth._in_hand.visible, "now it hangs on the runner's hip")
	_check(_game.guide.step.id == "shards" and _truth.places.values().all(func(place: MemoryPlace) -> bool: return place.target.enabled), "and four places wait for it")
	await _talk_to(_owen)
	_check("Four places" in _said(), "Owen knows where they are")
	_game.resume()

# --- The four places ---

func _test_places() -> void:
	for id: String in TruthJourney.PLACES:
		var place: MemoryPlace = _truth.places[id]
		await _place(place.ground(0.1) + Vector3(0.4, 0.0, 0.0))
		await _step(MoveCommand.new(), 60)
		_check(_truth._burn > 0.8, "%s: the lantern burns brighter there" % id)
		_check(_runner.interactions.current == place.target, "and can be raised")
		var before := _truth.count()
		for turn in 3:
			_game._open_interaction(place.target)
			if turn == 0:
				_check(place.is_raised and _game.guide.words == "Follow the blue stones", "the stones come back")
			var pilot := STONES.new()
			pilot.plot(_runner, place.spec.stones)
			for i in 60 * 30:
				if _truth.scene == "stone" or _runner.global_position.y < pilot.tops[0].y - 4.0:
					break
				await _step(pilot.command(), 1)
			if _truth.scene == "stone":
				break
			_truth._place = null
			place.lower()
			await _place(place.ground(0.1))
			await _step(MoveCommand.new(), 30)
		_check(_truth.scene == "stone" and not _runner.local_input.enabled, "a runner without any magic reaches the splinter")
		await _step(MoveCommand.new(), 60 * 3)
		_check(_game.valley.mood.memory > 0.7 and _game.camera.shot_share > 0.9, "and sees what the stone saw")
		if id == "vi_birds":
			_key(KEY_E)
		await _until_true(func() -> bool: return _truth.scene.is_empty(), 60 * 16)
		if id == "vi_count":
			await _wait(4)
			_check("How many came down" in _said(), "the seven lights come with a question")
			await _answer("Six")
			_check("not what the stone saw" in _said(), "a wrong answer")
			await _answer("Show me again")
			_check(_truth.scene == "stone", "shows it once more")
			_key(KEY_E)
			await _wait(4)
			await _answer("Seven")
			_check("how many went up" in _said(), "the right one asks the next")
			await _answer("Six")
		_check(_truth.count() == before + 1 and _progress.story.has(place.spec.echo) and _game.hud.page.is_empty() and _runner.local_input.enabled, "it is remembered from now on")
		_check(place.is_raised and place.left > 30.0, "and the stones wait until the runner is back")
	_check(_game.guide.step.id == "gate_vi", "all four: now to the gate")
	_truth.places.vi_count.left = 0.01
	await _step(MoveCommand.new(), 200)
	_check(not _truth.places.vi_count.is_raised and _game.valley.mood.memory < 0.05, "the light of that evening goes away again")

# --- At the gate ---

func _test_gate() -> void:
	await _look_away()
	await _until_true(func() -> bool: return _truth.post == "gate", 600)
	_check(_owen.global_position.distance_to(_game.valley.old_route.middle()) < 7.0, "Owen is at the gate before you")
	await _talk_to(_owen)
	_check("thirty years to look at those stones" in _said(), "and does not say how")
	await _answer("What happens now?")
	await _answer("Then I will look for you")
	await _place(_game.valley.old_route.beside(Vector3(0.2, 0.3, 2.2)))
	await _step(MoveCommand.new(), 30)
	_check(_truth._ring.enabled and _runner.interactions.current == _truth._ring, "the ring waits for its light")
	_key(KEY_E)
	await _wait(3)
	_check(_truth.scene == "ring" and _truth._in_ring.visible and not _truth._on_hip.visible, "the lantern goes back to where it belongs")
	await _until_true(func() -> bool: return _night.active(), 60 * 20)
	_check(_journey.place == NightLayout.ID and _night.scene == "intro" and _game.session.alone and _night.world.done, "and the ring remembers that evening")

# --- The evening ---

func _test_evening() -> void:
	_check(not _progress.visited.has(NightLayout.ID) and _night.world.visible and not _game.valley.residents[0].is_visible_in_tree(), "it is a world of its own")
	await _until_true(func() -> bool: return _night.scene == "run", 60 * 14)
	_check(_runner.local_input.enabled and _night.world.lit > 0.9, "a line of light, and the runner can run")
	for i in 60 * 30:
		await _step(MoveCommand.new(), 1)
		_runner._watch_footing(STEP)
		if _night.falls > 0:
			break
	_check(_night.falls == 1, "whoever stands still goes down with the ground")
	await _until_true(func() -> bool: return not _journey.travelling and _runner.is_on_floor(), 600)
	_check(NightLayout.local(_runner.global_position).z < 2.0 and _night.world.line - NightLayout.local(_runner.global_position).z > 12.0, "and gets another chance, with the light further away")
	_check(_game.astral.blocked.call() != "" and _game.magic.blocked.call(), "magic has no business in a memory")
	var pilot := RUNNER.new()
	pilot.plot(_runner)
	var closest := INF
	var steps := 0
	for i in 60 * 150:
		steps = i
		if _night.scene != "run":
			break
		await _step(pilot.command(), 1)
		_runner._watch_footing(STEP)
		closest = minf(closest, _night.world.line - NightLayout.local(_runner.global_position).z)
		if _journey.travelling:
			while _journey.travelling:
				await _step(MoveCommand.new(), 1)
			pilot.recover()
	_check(_night.scene == "still", "a runner without any magic reaches the gate (%d falls, %s)" % [pilot.falls.size(), str(pilot.falls)])
	print("     the light came as close as %.1f m, after %.0f s" % [closest, steps / 60.0])

func _test_still() -> void:
	_check(_night.world.frozen and _night.targets.values().all(func(target: InteractionTarget) -> bool: return target.enabled), "there the memory stands still")
	for id: String in _night.targets:
		var target: InteractionTarget = _night.targets[id]
		var out := (target.global_position - _night.world.gate_middle()) * Vector3(1, 0, 1)
		await _place(target.global_position * Vector3(1, 0, 1) + Vector3(0, NightLayout.LIFT + NightLayout.TERRACE + 0.1, 0) + out.normalized() * 0.5)
		await _step(MoveCommand.new(), 25)
		_check(_runner.interactions.current == target, "somebody can look at the %s" % id)
		_key(KEY_E)
		await _wait(4)
		_check(_game.hud.page == "dialogue" and not _said().is_empty(), "which says something")
		await _answer(NightRun.LOOKS[id][2])
	await _until_true(func() -> bool: return _night.scene == "turn", 60 * 4)
	_check(not _runner.local_input.enabled, "then the figure turns around")
	await _until_true(func() -> bool: return not _night.active(), 60 * 14)
	_check(_journey.place == "anchor" and _truth.has("vi_seen") and _progress.story.has("truth_held"), "and the runner wakes up beside the gate")
	await _step(MoveCommand.new(), 30)
	_check(_runner.is_on_floor() and _runner.global_position.distance_to(_game.valley.old_route.middle()) < 5.0 and _runner.local_input.enabled, "on solid ground")
	_check(_truth._in_ring.visible and _game.valley.old_route.whole > 0.5 and _game.valley.residents[0].is_visible_in_tree(), "where the lantern burns in the ring from now on")

func _test_after() -> void:
	_check(_game.guide.step.id == "owen_vi", "Owen wants to know")
	await _talk_to(_owen)
	for choice: String in ["The gate was opened from this side", "The other six cut the ground loose, to stop it", "Did they leave you behind?", "You are not mad, Owen", "I will"]:
		await _answer(choice)
	_check(_truth.has("vi_owen") and _game.guide.step.id == "tharser_vi", "and he sends you to Tharser")
	await _look_away()
	await _until_true(func() -> bool: return _truth.post == "plaza", 900)
	_check(true, "meanwhile he walks to the plaza")
	await _until_true(func() -> bool: return _journey.post.island == "willow" and _journey.guide.target.enabled, 1200)
	await _talk_to(_journey.guide)
	_check("Say it" in _said(), "Tharser knows that something happened")
	for choice: String in ["How many of you came down that night?", "Owen counted seven. So did I.", "One of them held the gate open", "They lied to you", "What do we do now?", "Next to me"]:
		await _answer(choice)
	_check(_truth.has("vi_tharser") and _progress.story.has("truth_list") and _game.guide.step.id == "choice", "and stops reading lists")
	await _until_true(func() -> bool: return _truth._line == TruthTale.COUNCIL.size(), 60 * 30)
	_check(true, "two voices far away have noticed")
	await _until_true(func() -> bool: return TruthTale.CIRCLE.keys().all(func(who: String) -> bool:
		var person := _game.valley.life.person_named(who)
		return person.stroll.here == TruthTale.CIRCLE[who] and person.stroll.doing == Stroll.Doing.RESTING), 60 * 120)
	_check(TruthTale.CIRCLE.keys().all(func(who: String) -> bool: return _game.valley.life.person_named(who).global_position.distance_to(_owen.global_position) < 6.5), "everybody comes to the plaza")

func _test_choice() -> void:
	await _talk_to(_owen)
	_check("the bread was free" in _said(), "Owen asks what to do")
	await _answer("What would you do?")
	await _answer("Let them sleep. Keep it between us")
	_check(_truth.scene == "kept" and not _runner.local_input.enabled, "the runner decides")
	await _step(MoveCommand.new(), 60 * 10)
	_check(_game.camera.shot_share > 0.9, "and sees what comes of it")
	await _until_true(func() -> bool: return _truth.scene.is_empty(), 60 * 14)
	_check(_truth.is_over() and _progress.chronicle.has("vi_kept") and _game.guide.line.chapter(6).is_done(), "chapter VI is over")
	await _step(MoveCommand.new(), 30)
	await _look_away()
	await _until_true(func() -> bool: return _truth.post.is_empty(), 900)
	_check(not _game.valley.life._gathered and _owen.stroll != null, "and life goes on")
	_check(_game.guide.chapter.number in [5, 7], "with the next chapter")
	await _talk_to(_owen)
	_check(_choices().has("Do they still not know?"), "a secret can still be told")
	await _answer("Do they still not know?")
	await _answer("Yes. Tell them everything")
	_check(_truth.scene == "told", "one day")
	_key(KEY_E)
	await _wait(4)
	_check(_truth.has("vi_told") and _truth.scene.is_empty(), "and then everybody knows")
	await _step(MoveCommand.new(), 30)
	await _talk_to(_game.valley.life.person_named("Tobias"))
	_check("I counted seven, runner" in _said(), "Tobias most of all")
	_game.resume()
	await _talk_to(_journey.guide)
	_check(_choices().has("What do you know about The Forsaken?"), "and Tharser answers questions now")
	_game.resume()

func _test_reload() -> void:
	_check(_progress.save_now(), "all of it is saved")
	var copy := ParkourProgress.new()
	copy._apply_state(JSON.parse_string(FileAccess.get_file_as_string(_save_path)))
	_check(["vi_lantern", "vi_birds", "vi_seam", "vi_order", "vi_count", "vi_seen", "vi_owen", "vi_tharser", "vi_told"].all(copy.chronicle.has), "and comes back")
	copy.free()
	await _place(_game.valley.old_route.beside(Vector3(0.2, 0.3, 2.2)))
	await _step(MoveCommand.new(), 40)
	_check(_runner.interactions.current == _truth._ring and _truth._ring.prompt == "Look back at that evening", "the ring still remembers, for whoever wants to run again")
	_key(KEY_E)
	await _until_true(func() -> bool: return _night.active(), 60 * 20)
	_key(KEY_E)
	await _wait(4)
	_check(_night.scene == "run", "the beginning can be skipped")
	_key(KEY_X)
	await _step(MoveCommand.new(), 20)
	_check(not _night.active() and _journey.place == "anchor", "and X wakes you up at any time")

func _test_trying_out() -> void:
	_game._practice(true)
	_game.developer.play_from("lantern")
	await _step(MoveCommand.new(), 30)
	_check(_progress.rehearsing and _game.guide.chapter.number == 6 and _game.guide.step.id == "lantern" and not _truth.has("vi_told"), "developers can start chapter VI from its first page")
	await _look_away()
	await _until_true(func() -> bool: return _truth.post == "arch", 600)
	_truth._go_on(_owen.target, "!lantern")
	_check(_truth.carries() and _truth.count() == 0, "with everything in it")
	_game._practice(false)
	await _step(MoveCommand.new(), 20)
	_check(not _progress.rehearsing and _truth.has("vi_told") and _truth.is_over(), "and the save has not changed")
