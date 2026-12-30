extends "res://tools/update_15_test.gd"
## 1.5.1: the Developer Tools. Every scene and move again, also in a loop, the
## story from any step, fights and missions on demand, and a knob for the rest,
## while the save of the player does not change at all.
##
## All of it takes a while. With "-- scenes 0" (a group), "-- scenes", "-- loop",
## "-- story", "-- knobs", "-- fights" or "-- back" it does only that part.

## Longer than any scene, in pictures of a sixtieth of a second.
const PATIENCE := 60 * 45

var _tools: DeveloperMode
var _scenes: ScenePlayer
var _own := {}
var _file := ""
var _at := Vector3.ZERO

func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	_save_path = "user://update_151_test_%s.json" % "_".join(asked)
	_forget()
	await _begin_game()
	_missions = _game.missions
	_journey = _game.journey
	_truth = _game.truth
	_tools = _game.developer
	_scenes = _tools.scenes
	_progress._apply_state(FOUR_CHAPTERS)
	_game.guide.refresh()
	_defense.remember(_progress.defended, true)
	_runner.automatic_simulation = true
	await _place(_beside_guide())
	await _frames(40)
	_check(_progress.save_now(), "there is a save of somebody who has come far")
	_own = _progress._snapshot()
	_file = FileAccess.get_file_as_string(_save_path)
	_at = _runner.global_position
	var all := asked.is_empty()
	if all:
		await _test_closed()
	_game._practice(true)
	await _frames(4)
	if all or asked[0] == "scenes":
		var groups := _scenes.groups()
		if asked.size() > 1:
			groups = [groups[int(asked[1])]]
		for group in groups:
			await _test_group_of_scenes(group)
	if all or asked[0] == "loop":
		await _test_loop()
	if all or asked[0] == "story":
		await _test_story()
	if all or asked[0] == "knobs":
		await _test_knobs()
	if all or asked[0] == "fights":
		await _test_fights()
	await _test_back()
	if all or asked[0] == "back":
		await _test_other_places()
	print("SUNSKIP 1.5.1 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _same_save() -> bool:
	return _progress.own_save() == _own and FileAccess.get_file_as_string(_save_path) == _file

## Closes whatever page is open and lets the game go on.
func _go_on() -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	await _frames(3)

# --- Without the developer mode ---

func _test_closed() -> void:
	_scenes.play(["beyond_ritual"], true)
	await _frames(2)
	_check(not _scenes.playing() and _magic.lent == 0, "without the developer mode no scene comes again")
	_key(KEY_L)
	_key(KEY_K)
	_key(KEY_O)
	await _frames(2)
	_check(not _scenes.playing() and not paused and _game.hud.page.is_empty(), "and its keys do nothing")

# --- Scenes ---

func _test_group_of_scenes(group: String) -> void:
	await _go_on()
	var ids := _scenes.of(group).map(func(act: ScenePlayer.Act) -> String: return act.id)
	var home := _runner.global_position
	_scenes.play(ids)
	var seen := []
	var wrong := []
	var last: ScenePlayer.Act = null
	var stuck := 0
	var blind := 0
	while _scenes.playing() and stuck < PATIENCE:
		if _scenes.act != last:
			if last != null:
				print("     %s: %.1f s" % [last.id, stuck / 60.0])
			last = _scenes.act
			seen.append(last.id)
			stuck = 0
		stuck += 1
		await physics_frame
		await process_frame
		if not _scenes.playing():
			break
		if _game.camera.shot_share < 0.5 and _scenes.clock > 0.3 and not _journey.travelling:
			blind += 1
		if _progress.save_now() and FileAccess.get_file_as_string(_save_path) != _file:
			wrong.append(last.id)
			break
	if last != null:
		print("     %s: %.1f s" % [last.id, stuck / 60.0])
	_check(seen == ids and stuck < PATIENCE, "%s: all %d of them play and end%s" % [group, ids.size(), "" if seen == ids else " %s" % str(seen)])
	_check(wrong.is_empty() and _same_save(), "%s: the save has not changed %s" % [group, str(wrong)])
	await _frames(2)
	_check(_game.hud.page == "development" and paused, "%s: and then the tools open again" % group)
	await _go_on()
	await _frames(20)
	_check(_runner.global_position.distance_to(home) < 0.6 and _journey.place == IslandAtlas.island_at(home), "%s: with the runner back where they were (%.2f m)" % [group, _runner.global_position.distance_to(home)])
	_check(_runner.local_input.enabled and _game.hud._cinema._wanted == 0.0 and _game.camera.shot_share == 0.0 and _runner.automatic_simulation, "%s: ready to go on" % group)
	_check((_game.valley.residents + _game.valley.life.folk + [_journey.guide]).all(func(person: Node3D) -> bool: return person.visible), "%s: and everybody in sight" % group)
	print("     %d pictures without a camera of its own" % blind)

func _test_loop() -> void:
	await _go_on()
	var home := _runner.global_position
	_key(KEY_O)
	await _frames(2)
	_check(_game.hud.page == "development" and paused, "O opens the tools")
	_check(_press("Scenes"), "with the scenes in front")
	var button := _game.hud._body.find_child("beyond_ritual", true, false) as Button
	_check(button != null and button.text == "The awakening", "and The Beyond at the top")
	button.pressed.emit()
	await _frames(3)
	_check(_scenes.playing() and _scenes.act.id == "beyond_ritual" and _scenes.looped and not paused, "one press and the awakening plays, over and over")
	_check(_journey.place == "beyond" and not _runner.local_input.enabled, "in The Beyond itself")
	var rounds := 0
	var before := _scenes.clock
	for i in PATIENCE * 3:
		await physics_frame
		await process_frame
		if _scenes.clock < before:
			rounds += 1
		before = _scenes.clock
		if rounds == 3:
			break
	_check(rounds == 3 and _scenes.playing(), "it begins again by itself, three times by now")
	_check(_same_save() and _magic.practice, "and nothing of it reaches the save")
	await _frames(90)
	_key(KEY_R)
	await _frames(1)
	_check(_scenes.clock < 0.2, "R begins it again")
	_key(KEY_K)
	await _frames(1)
	var stopped := _scenes.clock
	await _frames(30)
	_check(paused and is_equal_approx(_scenes.clock, stopped), "K freezes the picture")
	_key(KEY_V)
	await _wait(2)
	var from := _game.camera.view.global_position
	Input.action_press("move_forward")
	await _wait(40)
	Input.action_release("move_forward")
	_check(_game.camera.loose and _game.camera.view.global_position.distance_to(from) > 1.0 and paused, "V flies around it, even then")
	_key(KEY_V)
	_key(KEY_K)
	await _frames(3)
	_check(not paused and not _game.camera.loose and _scenes.playing(), "and both go back")
	_key(KEY_H)
	await _frames(2)
	_check(_game.hud.bare, "H leaves only the picture")
	_key(KEY_H)
	_key(KEY_L)
	await _frames(2)
	_check(not _scenes.looped, "L makes this the last time")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not _scenes.playing() and _game.hud.page == "development", "Esc stops and brings the tools back")
	await _go_on()
	await _frames(20)
	_check(_runner.global_position.distance_to(home) < 0.6 and not _game.hud.bare, "and the runner is home")
	_key(KEY_L)
	await _frames(3)
	_check(_scenes.playing() and _scenes.act.id == "beyond_ritual" and _scenes.looped, "outside the tools L plays the last one again")
	_scenes.play(["mark_3", "look_ritual"], false)
	await _frames(3)
	_check(_scenes.act.id == "mark_3", "another scene may come in between")
	_key(KEY_E)
	await _frames(3)
	_check(_scenes.act.id == "look_ritual", "E goes to the next one")
	_key(KEY_E)
	await _frames(3)
	_check(not _scenes.playing() and _game.hud.page == "development", "and after the last one it is over")
	await _go_on()

# --- The story ---

func _test_story() -> void:
	var line := _game.guide.line
	var wrong := []
	var rising := []
	var lost := []
	var count := 0
	for chapter in line.chapters:
		for step in chapter.steps:
			if chapter.later:
				continue
			count += 1
			_tools.play_from(step.id)
			await _frames(2)
			var next := _game.guide.step
			if next == null or next.id != step.id or _game.guide.chapter.number != chapter.number:
				wrong.append([step.id, next.id if next != null else "nothing"])
			if _progress.can_ascend():
				rising.append(step.id)
			if step.id == "home":
				if not _game.opening.active():
					wrong.append("home does not begin")
				_game.opening.let_go()
				_tools.go(IslandAtlas.spot(IslandAtlas.HOME))
			await _frames(6)
			if _runner.global_position.y < IslandAtlas.spot(_journey.place).arrival_point().y - 12.0:
				lost.append(step.id)
	_check(wrong.is_empty() and count > 20, "the story can begin at any of its %d steps %s" % [count, str(wrong)])
	_check(rising.is_empty(), "without a new phase in between %s" % str(rising))
	_check(lost.is_empty(), "and always on solid ground %s" % str(lost))
	_check(_progress.rehearsing and _same_save(), "all of it on a copy")
	# From the first step to the last without playing anything.
	_tools.play_from("meet")
	await _frames(2)
	var walked := []
	for i in 60:
		if _game.guide.step == null:
			break
		walked.append(_game.guide.step.id)
		_tools.finish_step()
		await _frames(2)
	_check(_game.guide.step == null and walked.size() >= count - 1, "every next step can be finished at once, %d in a row until nothing is left" % walked.size())
	_tools.play_from("wizard")
	await _frames(30)
	_check(_journey.place == "beyond" and _magic.arrived and not _magic.awakened, "what happens then is real: the wizard waits")
	_tools.go_to_goal()
	await _frames(30)
	_key(KEY_E)
	await _wait(4)
	_check(_game.hud.page == "dialogue", "\"Go to the next step\" ends right in front of him")
	_game.resume()
	_tools.stop_story()
	await _frames(4)
	_check(not _progress.rehearsing and _progress._snapshot() == _own, "and then the own story is back")
	_tools.play_own()
	await _frames(4)
	_check(_progress.rehearsing and _game.guide.step.id == "lantern", "the own story can go on as a copy as well")
	_progress.collect("a-sun-that-is-new")
	_tools.stop_story()
	await _frames(4)
	_check(_progress._snapshot() == _own and _same_save(), "without changing it")

# --- Everything with a number ---

func _test_knobs() -> void:
	await _go_on()
	var mood := _game.valley.mood
	_tools.speed = 0.25
	_check(is_equal_approx(Engine.time_scale, 0.25), "the game can go slower")
	_tools.speed = 1.0
	mood.stopped = true
	mood.hour = 22.0
	await _frames(20)
	_check(absf(mood.hour - 22.0) < 0.001, "the clock stands still")
	_tools.gloom = 1.0
	await _frames(400)
	_check(mood.gloom > 0.8, "the shadow of the Null comes when it is asked for (%.2f)" % mood.gloom)
	_tools.gloom = 0.0
	_progress.lent_level = 3
	_check(_magic.reach() == 3 and _magic.has("fireball"), "magic is as strong as the slider says")
	_progress.lent_level = 0
	var skills: Array = _progress.rules.skills.keys()
	_check(_magic.reach() == _magic.top() and skills.all(_progress.has_skill) and _magic.has("fireball"), "all %d abilities work" % skills.size())
	_progress.open_skills = false
	_check(not skills.any(_progress.has_skill) and _magic.reach() == _own.magic.level, "or only the ones that were earned")
	_progress.open_skills = true
	var speed := _progress.factor("speed")
	_tools.boost("speed", 2.0)
	_check(is_equal_approx(_progress.factor("speed"), speed * 2.0), "twice as fast is twice as fast")
	_tools.set_phase(7)
	_check(_progress.phase == 7 and _runner.mark.phase == 7, "the mark shows any phase")
	_tools.endless = true
	_tools.harmless = true
	_runner.stamina.value = 0.4
	await _frames(10)
	_check(_runner.stamina.value >= 0.4 and HollowField.tame and _game.astral.endless and _caster.endless, "nothing runs out, nothing hurts")
	_key(KEY_V)
	await _frames(3)
	_check(_game.camera.loose and not _runner.local_input.enabled, "the camera flies on its own, and the runner stays")
	_key(KEY_V)
	_key(KEY_F)
	await _frames(3)
	_check(_runner.flying, "F flies")
	_key(KEY_F)
	await _frames(3)
	_key(KEY_K)
	await _frames(3)
	_check(paused and _tools.frozen, "K freezes everything")
	_key(KEY_K)
	await _frames(3)
	_check(not paused, "and lets it go on")
	_check(_same_save(), "the save knows nothing about all this")

# --- Fights and missions ---

func _test_fights() -> void:
	await _go_on()
	_tools.harmless = true
	_tools.start_attack()
	await _frames(30)
	_check(_defense.fighting() and _journey.place == "wellspring", "an attack on Wellspring, right now (%s)" % Stage.keys()[_defense.stage])
	_tools.next_wave()
	await _frames(60)
	var first := _defense.wave
	_tools.next_wave()
	await _frames(60)
	_check(_defense.wave == first + 1, "the next wave when somebody asks for it (%d, then %d)" % [first, _defense.wave])
	var foes := _defense.foes.size()
	_tools.call_one(Kind.GAZER)
	await _frames(20)
	_tools.call_one(Kind.HERALD)
	await _frames(120)
	_check(_defense.herald() != null and _defense.foes.size() > foes, "a Gazer and a Herald on demand (%d, then %d)" % [foes, _defense.foes.size()])
	_tools.end_attack(true)
	await _frames(30)
	_check(_defense.stage == Stage.SAVED, "and a victory (%s)" % Stage.keys()[_defense.stage])
	_tools.start_attack()
	await _frames(30)
	_tools.end_attack(false)
	await _frames(30)
	_check(_defense.stage == Stage.LOST, "or a defeat (%s)" % Stage.keys()[_defense.stage])
	for wish: Array in [[7, "dusk", Goal.CLEANSING], [10, "autumn", Goal.HERALD], [3, "blossom", Goal.CROSSING], [30, "", -1]]:
		_tools.start_mission(wish[0], wish[1], wish[2])
		await _frames(10)
		await _into_mission()
		var plan := _missions.plan
		_check(_missions.inside and plan.level == wish[0] and wish[1] in ["", plan.land] and wish[2] in [-1, plan.goal], "mission %d on demand: %s, goal %d" % [wish[0], plan.land, plan.goal])
	_tools.start_mission(7, "dusk", Goal.CLEANSING)
	await _frames(10)
	await _into_mission()
	_tools.clear_mission()
	await _frames(60)
	_check(_missions.plan.crystals.size() > 0 and _missions.ready(), "the crystals break when they are told to")
	_tools.go_to_anchor()
	await _frames(20)
	_check(_runner.global_position.distance_to(_missions.plan.anchor) < 8.0, "the anchor is one press away (%.1f m)" % _runner.global_position.distance_to(_missions.plan.anchor))
	_tools.light_anchor()
	await _frames(120)
	_check(_missions.stage != MissionRun.Stage.OPEN, "and so is its light")
	_check(_same_save(), "no fight and no mission counts")
	_tools.go(IslandAtlas.spot(IslandAtlas.HOME))
	await _frames(20)

# --- And everything back ---

func _test_back() -> void:
	await _go_on()
	_game._practice(false)
	await _frames(30)
	_check(_progress._snapshot() == _own, "turning it off brings the own save back")
	_check(FileAccess.get_file_as_string(_save_path) == _file, "with the same file on disk")
	_check(_runner.global_position.distance_to(_at) < 1.0 and _journey.place == "willow", "and the runner where they were (%.2f m)" % _runner.global_position.distance_to(_at))
	_check(is_equal_approx(Engine.time_scale, 1.0) and _tools.gloom < 0.0 and not HollowField.tame and not _game.valley.mood.stopped and not _game.camera.loose and not _game.camera.alone and _magic.lent == 0 and not _runner.stamina.endless, "every knob is back")
	_check(_runner.mark.phase == _progress.phase and _game.guide.step.id == "lantern", "the mark and the story as well")
	_progress.collect("one-more")
	_check(_progress.save_now() and FileAccess.get_file_as_string(_save_path) != _file, "and from now on everything counts again")

## Turned on in the middle of something else.
func _test_other_places() -> void:
	_progress._apply_state(FOUR_CHAPTERS)
	_missions.prepare(2)
	_missions.begin()
	await _into_mission()
	await _frames(30)
	var there := _runner.global_position
	var land := _missions.plan
	_game._practice(true)
	await _frames(4)
	_tools.fly(true)
	_runner.global_position += Vector3(8.0, 6.0, 0.0)
	await _frames(20)
	_game._practice(false)
	await _frames(20)
	_check(_missions.inside and _missions.plan == land and _runner.global_position.distance_to(there) < 1.0, "somebody in a mission is back in that same mission")
	_game._practice(true)
	_scenes.play(["beyond_arrival"])
	await _frames(10)
	_check(_scenes.playing() and _journey.place == "beyond" and not _missions.is_open(), "a scene can begin in the middle of a mission")
	_scenes.stop()
	await _go_on()
	_check(_journey.place == "willow", "which is over then")
	_game._practice(false)
	await _frames(20)
	_check(_journey.place == "willow" and _runner.global_position.y > 0.0 and _progress.unfinished.has(2), "with the runner in Willow Run, and Tharser knows where they stopped")
	_missions.prepare(4)
	_missions.begin()
	for i in 600:
		if _journey.travelling:
			break
		await _frames(1)
	_game._practice(true)
	_scenes.play(["look_growth"])
	await _frames(10)
	_check(_scenes.playing() and not _journey.travelling and not _missions.is_open(), "a trip through a rift can be interrupted")
	_scenes.stop()
	await _go_on()
	_tools.start_mission(3, "", -1)
	await _into_mission()
	_check(_missions.inside and _missions.plan.level == 3, "and the next mission begins as always")
	_game._practice(false)
	await _frames(20)
	_check(_journey.place == "willow" and not _missions.is_open(), "it is gone when the tools are")
	_progress._apply_state(StoryProfile.fresh())
	_game.opening.begin()
	await _frames(60)
	_game._practice(true)
	_tools.go(IslandAtlas.spot("dawn"))
	await _frames(20)
	_check(not _game.opening.active() and _journey.place == "dawn", "even a new game can be left for a while")
	_game._practice(false)
	await _frames(4)
	_check(_game.opening.active() and _game.opening.scene == "born" and _journey.place == HomeLayout.ID, "and begins again afterwards")

func _into_mission() -> void:
	for i in 60 * 20:
		await _frames(1)
		if _missions.inside and not _journey.travelling:
			return

func _press(label: String) -> bool:
	for node in _game.hud._body.find_children("*", "Button", true, false):
		var button := node as Button
		if button.text == label and not button.disabled:
			button.pressed.emit()
			return true
	return false
