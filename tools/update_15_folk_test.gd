extends "res://tools/update_15_test.gd"
## 1.5: the thread of the story, on the screen and in the Field guide, and the
## people who walk around in Willow Run, day and night.

var _life: VillageLife

func _run() -> void:
	_save_path = "user://update_15_folk_test.json"
	_forget()
	await _begin_game()
	_missions = _game.missions
	_journey = _game.journey
	_truth = _game.truth
	_owen = _game.valley.resident("Owen")
	_life = _game.valley.life
	await _test_story_card()
	await _test_story_page()
	_test_every_step()
	await _test_paths()
	_test_people()
	await _test_a_minute()
	await _test_company()
	await _test_full_speed()
	await _test_talk()
	await _test_night()
	print("SUNSKIP 1.5 FOLK QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

# --- The story, always in sight ---

func _test_story_card() -> void:
	var card: StoryCard = _game.hud.story
	await _step(MoveCommand.new(), 60)
	_check(card.is_shown() and card.words() == _game.guide.words and _game.guide.chapter.number == 1, "the next step stands on the screen: %s" % card.words())
	_progress.met_guide = true
	_game.guide.refresh()
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"south_end"], 0.1))
	await _step(MoveCommand.new(), 120)
	_check(_game.guide.chapter.number == 2 and card.words() == _game.guide.words, "after the first step comes the second: %s" % card.words())
	_check(_game.guide.goal.is_finite() and card._sign > 0.0, "and a sign shows where")
	_game.preferences.guidance = 1
	await _step(MoveCommand.new(), 60)
	_check(card.is_shown() and card._sign == 0.0, "who only wants the words gets only the words")
	_game.preferences.guidance = 0
	await _step(MoveCommand.new(), 60)
	_check(not card.is_shown(), "and who wants neither sees neither")
	_game.preferences.guidance = 2
	_progress.visited["dawn"] = true
	_game.guide.refresh()
	await _step(MoveCommand.new(), 120)
	_check(_game.guide.step.id == "lessons" and card._count.text == "0 / 5", "what has to be counted is counted")

func _test_story_page() -> void:
	_game.hud.show_journal()
	await _wait(4)
	await _open_tab("Story")
	var pages: Array[Node] = _game.hud._body.find_children("*", "StoryPage", true, false)
	_check(pages.size() == 1, "the Field guide has a Story tab")
	if pages.is_empty():
		return
	var labels := _choices().filter(func(text: String) -> bool: return text.contains("   "))
	_check("II   Beyond the Rift" in labels and "III   ?" in labels, "it keeps the names of later chapters to itself %s" % str(labels))
	_check("Learn the five lessons" in _labels(pages[0]) and not "violet" in _labels(pages[0]), "and it does not give away what comes next")
	_game.resume()
	_progress._apply_state(FOUR_CHAPTERS)
	_game.guide.refresh()
	_game.hud.show_journal()
	await _wait(4)
	await _open_tab("Story")
	await _answer("V   Astral Ascension")
	await _answer("Follow this chapter")
	_check(_game.guide.chapter.number == 5, "somebody can follow another chapter first")
	await _answer("VI   Fractured Truths")
	await _answer("Follow this chapter")
	_check(_game.guide.chapter.number == 6, "and change their mind")
	_game.resume()

## Every step of the story has words, a tip and a place that exists.
func _test_every_step() -> void:
	var odd := []
	for chapter in _game.guide.line.chapters:
		if chapter.later:
			continue
		for step in chapter.steps:
			if step.words.is_empty() or step.tip.is_empty() or step.words.length() > 48:
				odd.append(step.id)
			if not step.place.is_empty() and step.place != "sun" and _game.guide._where(step.place).is_empty():
				odd.append(step.id + " " + step.place)
	_check(odd.is_empty(), "every step says what, how and where %s" % str(odd))

# --- Where they walk ---

func _test_paths() -> void:
	var space := root.world_3d.direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.31
	body.height = 1.3
	var question := PhysicsShapeQueryParameters3D.new()
	question.shape = body
	var out: Array[RID] = [_runner.get_rid()]
	for person in _life._everybody:
		out.append((person.get_node(^"Body") as StaticBody3D).get_rid())
	question.exclude = out
	var ray := PhysicsRayQueryParameters3D.new()
	ray.exclude = out
	await physics_frame
	var blocked := {}
	var floating := []
	var steep := []
	for way: Array in VillagePaths.WAYS:
		for back in 2:
			var ends := PackedVector2Array([VillagePaths.SPOTS[way[back]], VillagePaths.SPOTS[way[1 - back]]])
			# Whoever comes along keeps to the right.
			var aside := (ends[1] - ends[0]).normalized().orthogonal() * -Stroll.LANE
			for lane: PackedVector2Array in [ends, Stroll._to_the_right(ends), PackedVector2Array([ends[0] + aside, ends[1] + aside])]:
				var last := INF
				var count := ceili(lane[0].distance_to(lane[1]) / 0.2)
				for i in count + 1:
					var at := lane[0].lerp(lane[1], float(i) / count)
					var ground := ExpansionLayout.ground(at)
					question.transform = Transform3D(Basis.IDENTITY, ground + Vector3.UP * (0.42 + body.height * 0.5))
					for hit in space.intersect_shape(question, 4):
						blocked["%s to %s: %s at %s" % [way[back], way[1 - back], _game.get_path_to(hit.collider), hit.collider.global_position]] = at
					ray.from = ground + Vector3.UP * 1.5
					ray.to = ground + Vector3.DOWN * 3.0
					var floor_hit := space.intersect_ray(ray)
					if floor_hit.is_empty() or absf(floor_hit.position.y - ground.y) > 0.06:
						floating.append([way, at, snappedf(floor_hit.position.y - ground.y, 0.01) if not floor_hit.is_empty() else INF])
					if last < INF and absf(ground.y - last) > 0.2 * 0.5:
						steep.append([way, at])
					last = ground.y
	_check(blocked.is_empty(), "nothing stands on the %d ways through the village %s" % [VillagePaths.WAYS.size(), str(blocked)])
	_check(floating.is_empty(), "their feet are on the ground everywhere %s" % str(floating.slice(0, 3)))
	_check(steep.is_empty(), "and nowhere is it too steep %s" % str(steep.slice(0, 3)))
	var lost := []
	for who: String in VillageLife.DAYS:
		for place: Dictionary in VillageLife.DAYS[who]:
			if VillagePaths.route(VillageLife.DAYS[who][0].spot, place.spot).is_empty():
				lost.append([who, place.spot])
	for spot: StringName in VillageLife.PLAYGROUND + VillageLife.BEDS.values():
		if VillagePaths.route(&"plaza", spot).is_empty():
			lost.append(spot)
	_check(lost.is_empty(), "everybody can get where they want to be %s" % str(lost))

# --- Who they are ---

func _test_people() -> void:
	_check(_life.folk.size() == 5 and _life._everybody.size() == 8, "five new people live in Willow Run, next to Finn, Owen and Marcus")
	var looks := {}
	for person in _life._everybody:
		looks["%s %s %.2f" % [person.profile.outfit.resource_path if person.profile.outfit != null else "", person.profile.speaker, person.profile.size]] = true
	_check(looks.size() == 8, "and nobody looks like somebody else")
	var children := _life.folk.filter(func(person: TrailNPC) -> bool: return person.profile.size < 0.8)
	_check(children.size() == 2, "two of them are children")
	for who: String in FolkTalk.LINES:
		for now: Dictionary in [{}, {"told": true}, {"kept": true}, {"defended": true}, {"night": true}]:
			if FolkTalk.opening(who, now).is_empty():
				_check(false, "%s has something to say" % who)
	_check(VillageLife.CALLS.keys().all(func(who: String) -> bool: return _life.person_named(who) != null), "everybody has something to call out")

## The runner stands at the far end of the island for a while.
func _test_a_minute() -> void:
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"north_end"], 0.1))
	_game.valley.mood.hour = 11.0
	var way := {}
	var last := {}
	var spots := {}
	var sunk := []
	var turns := 0
	var hare := _life._hare
	var worst := 0.0
	var close := INF
	var pair := ""
	var walls := {}
	var space := root.world_3d.direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.2
	var question := PhysicsShapeQueryParameters3D.new()
	question.shape = body
	question.collision_mask = 0xFFFFFFFF & ~4
	question.exclude = [_runner.get_rid()]
	for person in _life._everybody:
		way[person.profile.speaker] = 0.0
		last[person] = person.position
		spots[person] = {}
	for i in 90 * 60:
		await physics_frame
		await process_frame
		if i % 6 != 0:
			continue
		for person in _life._everybody:
			var moved := person.position.distance_to(last[person])
			worst = maxf(worst, moved)
			way[person.profile.speaker] += moved
			last[person] = person.position
			spots[person][person.stroll.goal()] = true
			if absf(person.position.y - ValleyGround.height(person.position.x, person.position.z)) > 0.02:
				sunk.append(person.name)
			question.transform = Transform3D(Basis.IDENTITY, person.global_position + Vector3.UP * (0.42 + body.height * 0.5))
			for hit in space.intersect_shape(question, 2):
				walls["%s in %s" % [person.name, _game.get_path_to(hit.collider)]] = person.position
		if _life._hare != hare:
			hare = _life._hare
			turns += 1
		for a in _life._everybody.size():
			for b in a:
				var one := _life._everybody[a]
				var other := _life._everybody[b]
				if one.position.distance_to(other.position) < close:
					close = one.position.distance_to(other.position)
					pair = "%s %s %.1f, %s %s %.1f at %s" % [one.name, one.stroll.goal(), one.stroll.speed, other.name, other.stroll.goal(), other.stroll.speed, one.position]
	print("     in a minute and a half: ", way)
	var walkers := way.values().filter(func(meters: float) -> bool: return meters > 5.0)
	_check(walkers.size() >= 6, "most of them have been somewhere else")
	_check(sunk.is_empty(), "with both feet on the ground")
	_check(walls.is_empty(), "and out of the walls %s" % str(walls))
	_check(worst < 1.2, "nobody jumps from one place to another (%.2f m in a tenth of a second)" % worst)
	_check(turns >= 3 and way.Jory > 15.0 and way.Pim > 15.0, "the children take turns running after each other (%d times)" % turns)
	_check(close > 0.25, "and nobody walks through anybody (%.2f m apart, %s)" % [close, pair])

# --- When somebody comes along ---

## Everybody else stays far away, so somebody has the village to themselves.
func _alone(who: String) -> void:
	var far := [&"north", &"mill", &"footbridge", &"edge", &"ropes", &"north_end"]
	for person in _life.folk:
		if person.profile.speaker != who:
			person.stroll.stand_at({"spot": far.pop_back(), "rest": Vector2(60, 90)})
			person.stroll._rest = 90.0
	_life._breath = 90.0

func _test_company() -> void:
	_alone("Tobias")
	var tobias := _life.person_named("Tobias")
	var stroll := tobias.stroll
	stroll.stand_at({"spot": &"plaza_west", "rest": Vector2(5, 6)})
	stroll.walk_to(&"west")
	await _step(MoveCommand.new(), 40)
	_check(stroll.is_walking() and stroll.speed > 0.4, "Tobias is on his way")
	var nose := Basis(Vector3.UP, tobias.rotation.y) * Vector3.FORWARD
	_life._next_call["Tobias"] = 0.0
	await _place(tobias.global_position + nose * 2.0 + Vector3.UP * 0.1)
	await _step(MoveCommand.new(), 40)
	_check(stroll.doing == Stroll.Doing.WATCHING and stroll.speed == 0.0, "he stops for somebody who stands in his way")
	var toward := _runner.global_position - tobias.global_position
	await _step(MoveCommand.new(), 60)
	_check((Basis(Vector3.UP, tobias.rotation.y) * Vector3.FORWARD).dot((toward * Vector3(1, 0, 1)).normalized()) > 0.9, "and looks at them")
	_check(tobias._words != null and tobias._words.text in VillageLife.CALLS["Tobias"], "with a few words: %s" % (tobias._words.text if tobias._words != null else "-"))
	_check(_life._next_call["Tobias"] > 30.0, "which he does not repeat all the time")
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"south_end"], 0.1))
	await _until_true(func() -> bool: return stroll.here == &"west", 60 * 20)
	_check(stroll.here == &"west" and stroll.doing == Stroll.Doing.RESTING, "afterwards he goes on to where he was going")

## Somebody who runs through the village is not stopped by the people in it.
func _test_full_speed() -> void:
	var stops := []
	var steps := []
	for who: String in ["Ada", "Pim"]:
		var person := _life.person_named(who)
		_alone(who)
		for sprint: bool in [false, true]:
			person.stroll.stand_at({"spot": &"plaza", "rest": Vector2(30, 40)})
			person.stroll.wanders = false
			var there := person.position
			# From the south side of the plaza, straight at whoever stands there.
			await _place(ExpansionLayout.ground(Vector2(-6.75, 17.6), 0.1))
			var way := ((there - _runner.global_position) * Vector3(1, 0, 1)).normalized()
			var least := INF
			var slowest := INF
			for i in 110:
				var command := _input(way, sprint)
				await _step(command, 1)
				if i > 25:
					slowest = minf(slowest, Vector2(_runner.velocity.x, _runner.velocity.z).length())
				least = minf(least, _runner.global_position.distance_to(person.global_position))
				if (_runner.global_position - there).dot(way) > 1.6:
					break
			if slowest < 4.6 or (_runner.global_position - there).dot(way) < 1.5:
				stops.append([who, sprint, slowest])
			steps.append(snappedf(least, 0.01))
			await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"north_end"], 0.1))
			await _step(MoveCommand.new(), 150)
			if person.position.distance_to(there) > 0.05:
				stops.append([who, "does not come back", person.position.distance_to(there)])
		person.stroll.wanders = who == "Ada"
	_check(stops.is_empty(), "nobody in the village stops a runner, and they go back to where they stood %s %s" % [str(steps), str(stops)])

func _test_talk() -> void:
	_alone("Nell")
	var nell := _life.person_named("Nell")
	nell.stroll.stand_at({"spot": &"plaza_west", "rest": Vector2(5, 6)})
	nell.stroll.walk_to(&"store")
	await _step(MoveCommand.new(), 30)
	await _place(nell.global_position + Basis(Vector3.UP, nell.rotation.y) * Vector3(0.0, 0.1, -1.1))
	# Looking at her, because somebody else may stand close by as well.
	_runner.rotation.y = atan2(_runner.global_position.x - nell.global_position.x, _runner.global_position.z - nell.global_position.z)
	_game.camera.face((nell.global_position - _runner.global_position) * Vector3(1, 0, 1))
	await _step(MoveCommand.new(), 10)
	_check(_runner.interactions.current == nell.target, "somebody who walks can be spoken to")
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and _said() == FolkTalk.opening("Nell", _game.village._what_is_known()), "Nell says something: %s" % _said().left(40).replace("\n", " "))
	var at := nell.position
	await _wait(60)
	var toward := (_runner.global_position - nell.global_position) * Vector3(1, 0, 1)
	_check(nell.position.distance_to(at) < 0.4 and (Basis(Vector3.UP, nell.rotation.y) * Vector3.FORWARD).dot(toward.normalized()) > 0.9, "she stands still for it and turns around, also while the world waits")
	var first: String = _choices()[0]
	await _answer(first)
	_check(_said() == FolkTalk.QUESTIONS["Nell"][0][1] and not first in _choices(), "she answers a question once")
	_game.resume()
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"south_end"], 0.1))
	await _step(MoveCommand.new(), 90)
	_check(not nell.stroll.held and nell.process_mode == Node.PROCESS_MODE_INHERIT, "and goes back to work")

# --- Night ---

func _test_night() -> void:
	await _place(ExpansionLayout.ground(VillagePaths.SPOTS[&"west_fork"], 0.1))
	_game.valley.mood.light = SkyMood.Light.CYCLE
	_game.valley.mood.hour = 0.5
	await _step(MoveCommand.new(), 30)
	_check(_life.is_dark(), "it gets dark")
	var sleepers := ["Nell", "Ada", "Jory", "Pim"].map(_life.person_named)
	await _until_true(func() -> bool:
		_game.valley.mood.hour = 0.5
		return sleepers.all(func(person: TrailNPC) -> bool: return not person.target.enabled), 60 * 60)
	await _step(MoveCommand.new(), 60)
	_check(sleepers.all(func(person: TrailNPC) -> bool: return not person.target.enabled and not person.model.visible), "Nell, Ada and the children go inside")
	_check(["Tobias", "Finn", "Owen", "Marcus"].map(_life.person_named).all(func(person: TrailNPC) -> bool: return person.target.enabled and person.model.visible), "Tobias, Finn and Owen stay up")
	_check(FolkTalk.opening("Tobias", _game.village._what_is_known()).begins_with("This is my hour"), "and Tobias knows that it is his hour")
	_life._breath = 2.0
	_game.valley.mood.hour = 9.0
	await _step(MoveCommand.new(), 120)
	_check(not _life.is_dark() and sleepers.all(func(person: TrailNPC) -> bool: return person.target.enabled and person.model.visible and person.model.scale.x > 0.5), "in the morning everybody is back")
	await _step(MoveCommand.new(), 60 * 20)
	_check(sleepers.any(func(person: TrailNPC) -> bool: return person.stroll.doing == Stroll.Doing.WALKING or person.stroll.goal() != VillageLife.BEDS[person.profile.speaker]), "and out again")
