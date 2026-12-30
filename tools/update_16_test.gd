extends "res://tools/update_15_test.gd"
## 1.6: The Center. The way there by asking Tharser, a run of waves from the
## crystal to the result, boosts, weapons, what is saved of it, the Developer
## Tools for it, and sensible answers to questions about nothing in particular.
##
## With "-- talk", "-- war", "-- hands" or "-- tools" it does only that part.

const War := CenterWar.Stage

var _war: CenterWar
var _center: CenterDesk
var _blade: BladeFighter
var _talk: Conversation

func _run() -> void:
	var asked := OS.get_cmdline_user_args()
	_save_path = "user://update_16_test_%s.json" % "_".join(asked)
	_forget()
	await _begin_game()
	_journey = _game.journey
	_war = _game.war
	_center = _game.center
	_blade = _game.blade
	_talk = _game.talk
	var all := asked.is_empty()
	if all or asked[0] == "talk":
		_test_odd_subjects()
		_test_what_they_say()
		await _test_asking_for_a_rift()
	if all or asked[0] == "war":
		_test_plan()
		_test_boosts()
		await _test_from_the_title()
		await _test_waves()
		await _test_going_down()
		_test_keeping()
	if all or asked[0] == "hands":
		await _test_weapons()
		await _test_blows()
	if all or asked[0] == "tools":
		await _test_tools()
	print("SUNSKIP 1.6 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _titles() -> Array:
	return _game.hud.find_children("*", "Button", true, false).filter(func(one: Button) -> bool: return one.is_visible_in_tree()).map(func(one: Button) -> String: return one.text)

func _until_stage(stage: int, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if _war.stage == stage:
			return true
		await physics_frame
	return false

func _go_there() -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	_center.start_here()
	await _frames(20)

# --- Questions about nothing in particular ---

func _test_odd_subjects() -> void:
	var wrong := []
	for pair: Array in [["do you like cookies", "sweets"], ["wil je een koekje", "sweets"], ["COOKIES?!", "sweets"], ["heb je cooookies of koekejs", "sweets"], ["what is your favourite cookie", "sweets"], ["can you bake a pancake", "sweets"],
		["do you want coffee", "drink"], ["ik heb dorst", "drink"], ["do you have a dog", "animals"], ["heb je huisdieren", "animals"], ["do you play minecraft", "machine"], ["hoeveel kost een auto", "machine"],
		["what is the capital of france", "faraway"], ["who is messi", "faraway"], ["do you like football", "sport"], ["kun je mijn huiswerk maken", "homework"], ["do you have money", "money"], ["what day is it today", "clock"],
		["hoe laat is het", "clock"], ["what is your favorite color", "color"], ["ik ben ziek", "sick"], ["what is 7 x 8", "sums"], ["wat is twee keer drie", "sums"], ["2+2", "sums"], ["how much is ten minus four", "sums"]]:
		for who: String in ["Nell", "Owen", "Tharser"]:
			if _talk.understand(who, pair[0]) != Conversation.ODD + pair[1]:
				wrong.append("%s: %s" % [pair[0], _talk.understand(who, pair[0])])
	_check(wrong.is_empty(), "cookies are cookies, a dog is a dog and a sum is a sum %s" % str(wrong))
	wrong.clear()
	for pair: Array in [["are you a computer", "real"], ["what are the hollow", "hollow"], ["i want to train", "school"], ["what is this blue mark", "mark"], ["where is the crystal", "center"], ["who are the ashborn", "war"], ["how do i get a sword", "blades"],
		["what happens when i fall off", "fall"], ["you talk like an old goat", "insult"], ["how much does an apple cost", "shop"], ["can we play together", "friends"], ["what is for dinner", "food"]]:
		if _talk.understand("Finn", pair[0]) != pair[1]:
			wrong.append("%s: %s" % [pair[0], _talk.understand("Finn", pair[0])])
	_check(wrong.is_empty(), "and what belongs to the story stays that %s" % str(wrong))
	_check(OddSubjects.sum("what is 12 + 30") == "42" and OddSubjects.sum("zeven min negen") == "-2" and OddSubjects.sum("owen and tharser").is_empty() and OddSubjects.sum("one of two islands").is_empty(), "sums are right, and only sums are sums")

func _test_what_they_say() -> void:
	var wrong := []
	for who: String in Conversation.VOICES:
		var voice: GDScript = Conversation.VOICES[who]
		for id: String in OddSubjects.WORDS.keys() + ["sums"]:
			var lines: Array = voice.ODD.get(id, [])
			if lines.is_empty():
				wrong.append("%s has nothing for %s" % [who, id])
			for text: String in lines:
				if text.length() > 330 or ("{" in text and not id in ["machine", "faraway", "sums"]) or (id in ["machine", "faraway"] and who != "Tharser" and not "{word}" in text) or (id == "sums" and not "{sum}" in text):
					wrong.append("%s about %s" % [who, id])
		for text: String in voice.LOST:
			if not ("not" in text or "no idea" in text or "Dunno" in text or "What do you mean" in text or "lost me" in text or "cannot" in text):
				wrong.append("%s does not say that they do not know: %s" % [who, text])
	_check(wrong.is_empty(), "everybody has something of their own to say, or says that they do not know %s" % str(wrong))
	var topic := _talk.understand("Pim", "do you have an iphone")
	_check("“Iphone”" in _talk.words_for("Pim", topic), "somebody who never saw a phone asks what it is")
	topic = _talk.understand("Owen", "what is 6 times 7")
	_check("42" in _talk.words_for("Owen", topic), "Owen can count")
	topic = _talk.understand("Nell", "do you like cookies")
	_check("inger cookies" in _talk.words_for("Nell", topic) and not _talk.follow_ups("Nell", topic).is_empty(), "and Nell knows about cookies")
	_check("A crystal" in _talk.words_for("Tharser", "center"), "Tharser knows what The Center is")
	_check("I do not know" in _talk.words_for("Tharser", "why") , "and says so when he does not know why")

func _ask_him(words: String) -> void:
	if not _game.hud.page.is_empty():
		_game.resume()
	_game._open_interaction(_journey.guide.target)
	await _wait(4)
	_talk.ask(_journey.guide.target, words)
	await _wait(4)

func _test_asking_for_a_rift() -> void:
	await _place(_beside_guide())
	_check(not _journey.asked_to_travel("take me to the center"), "before the lessons he does not take anybody along")
	_progress._apply_state(FOUR_CHAPTERS)
	_game.guide.refresh()
	await _frames(20)
	await _ask_him("can you take me to wellspring please")
	_check("Wellspring" in _said() and "Open the rift" in _titles(), "whoever asks Tharser to go somewhere gets a rift")
	await _ask_him("ik wil reizen")
	_check("Where to" in _said() and "The Center" in _titles(), "without a place he asks where to")
	await _ask_him("breng me naar the beyond")
	_check("not mine" in _said(), "The Beyond is not his to open")
	await _ask_him("take me to willow run")
	_check("standing on it" in _said(), "and nobody travels to where they are")
	await _ask_him("how does a rift work")
	_check(not "Where to" in _said() and not "Say when" in _said(), "a question about rifts is still a question")
	await _ask_him("breng me naar het kristal")
	_check("unstable" in _said() and "Open the rift" in _titles(), "about The Center he tells something first")
	await _answer("Why did it become unstable?")
	_check("I do not know" in _said(), "but nobody knows why it became unstable")
	await _answer("Open the rift")
	for i in 60 * 14:
		await physics_frame
		if _journey.place == CenterLayout.ID and not _journey.travelling:
			break
	_check(_journey.place == CenterLayout.ID and _war.here(), "his rift goes there")
	await _frames(30)
	_check(_blade.drawn and _runner.lent.size() == 2, "with a weapon in hand, and a mark that burns brighter")
	await _ask_him("take me home")
	_check("Open the rift" in _titles(), "and he takes you home when you ask")
	_game.resume()

# --- The waves on paper ---

func _test_plan() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var before := 0.0
	var wrong := []
	for wave in range(1, 41):
		for crowd: int in [1, 3, 10]:
			var kinds := WarPlan.muster(wave, crowd, dice)
			if kinds.is_empty() or kinds.size() > 215:
				wrong.append("wave %d for %d: %d" % [wave, crowd, kinds.size()])
			var bosses := kinds.filter(func(kind: int) -> bool: return kind in [HollowCreature.Kind.HERALD, HollowCreature.Kind.WARLORD]).size()
			if (wave % 5 == 0) != (bosses > 0):
				wrong.append("wave %d has %d leaders" % [wave, bosses])
		var life := WarPlan.life(HollowCreature.Kind.BRUTE, wave, 1)
		if life < before:
			wrong.append("wave %d is weaker" % wave)
		before = life
	_check(wrong.is_empty(), "forty waves, a leader in every fifth, and they only get stronger %s" % str(wrong))
	_check(WarPlan.muster(9, 6, dice).size() > WarPlan.muster(9, 1, dice).size(), "more friends, more of them")

func _test_boosts() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	var bag := WarBoosts.new()
	var wrong := []
	for turn in 80:
		var three := bag.offer(dice, turn % 2 == 0)
		if three.size() != 3 or (three[0] == three[1] and three[0] != "rest"):
			wrong.append(three)
		for id in three:
			if WarBoosts.words(id).is_empty() or "%" in WarBoosts.words(id) and WarBoosts.words(id).count("%") > 1:
				wrong.append(id)
			if turn % 2 == 1 and id in ["focus", "well"]:
				wrong.append("magic for somebody without it")
		bag.take(three[0])
	_check(wrong.is_empty(), "always three to choose from, and magic only for who has it %s" % str(wrong))
	_check(WarBoosts.LIST.keys().all(func(id: String) -> bool: return bag.level(id) <= WarBoosts.LIST[id].most), "nothing grows past its end")

# --- A run ---

func _test_from_the_title() -> void:
	_progress._apply_state({})
	await _go_there()
	_check(_journey.place == CenterLayout.ID and _runner.is_on_floor(), "from the title screen it starts at The Center")
	_check(_blade.weapon == "longsword" and _blade.drawn, "with a longsword")
	_check(_game.opening.wanted() and not _progress._has_history(), "and the story still has its beginning ahead")
	_check(_war.place.crystal_target.enabled and _war.stage == War.IDLE, "nothing happens until somebody touches the crystal")

func _test_waves() -> void:
	_center.open(_war.place.crystal_target)
	_check(_war.stage == War.COMING and _war.wave == 1 and _war.taking_part(), "the crystal calls the first wave")
	await _frames(3)
	_check(not _war.place.crystal_target.enabled, "and cannot be touched again meanwhile")
	_check(await _until_stage(War.FIGHT, 8.0), "it comes")
	for i in 60 * 6:
		await physics_frame
		_war.health = _war.full_health()
		if _war.foes.size() >= 3:
			break
	_check(_war.foes.size() >= 3 and _war.left() > 0, "through the rifts around the field")
	var level: int = _progress.magic.xp + _progress._stats.mastery.xp
	_war.finish_wave()
	_check(await _until_stage(War.BREAK, 6.0) and _war.cleared == 1, "when nobody is left the wave is over")
	for i in 60 * 5:
		await process_frame
		if _game.hud.page == "boost":
			break
	_check(_game.hud.page == "boost" and paused and _war.offer.size() == 3, "then the world waits for a choice out of three")
	_check(_progress._stats.mastery.xp + _progress.magic.xp != level, "and there is XP for it")
	var press := InputEventKey.new()
	press.physical_keycode = KEY_2
	press.keycode = KEY_2
	press.pressed = true
	var wanted := _war.offer[1]
	root.push_input(press)
	await _wait(4)
	_check(not paused and _war.boosts.level(wanted) == 1 and _war.offer.is_empty(), "2 takes the middle one")
	_check(await _until_stage(War.COMING, 12.0) and _war.wave == 2, "the next wave follows by itself")
	_war.skip_to(5)
	_check(await _until_stage(War.FIGHT, 8.0), "a fifth wave")
	var leader := false
	for i in 60 * 25:
		await physics_frame
		_war.health = _war.full_health()
		if not _runner.is_on_floor() and _runner.global_position.y < CenterLayout.LIFT - 6.0:
			break
		leader = _war.foes.values().any(func(foe: CenterWar.Fighter) -> bool: return foe.kind in [HollowCreature.Kind.HERALD, HollowCreature.Kind.WARLORD])
		if leader:
			break
	_check(leader and _war.boss_shares() != Vector2.ZERO, "brings a leader")

func _test_going_down() -> void:
	_war._safe = 0.0
	var before := _war.health
	_war.take(20.0)
	_check(_war.health < before, "a hit costs health")
	_war.heal(500.0)
	_check(is_equal_approx(_war.health, _war.full_health()), "and it never gets past full")
	_war._safe = 0.0
	_war.take(9999.0)
	_check(_war.down, "at nothing the runner is down")
	_check(await _until_stage(War.OVER, 6.0), "alone that ends the run")
	for i in 60 * 6:
		await process_frame
		if _game.hud.page == "war_result":
			break
	_check(_game.hud.page == "war_result", "with a page about it")
	_check(_progress.war_runs == 1 and _progress.war_best == _war.best and _progress.war_best >= 1, "the best wave is kept (%d)" % _progress.war_best)
	_check(not _progress._has_history(), "a run is not a story: the beginning still waits")
	_game.resume()
	await _frames(100)
	_check(_war.place.crystal_target.enabled, "and the crystal can be touched again. Nobody has conquered it")

func _test_keeping() -> void:
	_progress.war_best = 7
	_progress.choose_weapon("curved")
	var state: Dictionary = JSON.parse_string(JSON.stringify(_progress._snapshot()))
	_progress._apply_state({})
	_check(_progress.best_wave() == 0 and _progress.weapon.is_empty(), "a new save knows nothing of it")
	_progress._apply_state(state)
	_check(_progress.best_wave() == 7 and _progress.weapon == "curved" and _progress.war_runs == 1, "a save brings back the best wave and the weapon")
	_progress._apply_state({"version": 1, "center": {"best": -4, "weapon": "banana", "runs": "x"}})
	_check(_progress.best_wave() == 0 and _progress.weapon.is_empty(), "and nonsense in a save does no harm")

# --- Weapons ---

func _test_weapons() -> void:
	await _go_there()
	_progress.war_best = 6
	_check(Armory.ids().size() == 8 and Armory.ids().all(func(id: String) -> bool: return Armory.icon(id) != null), "eight weapons, each with a picture")
	_center.open(_war.place.rack_target)
	await _wait(4)
	var cards := _game.hud.find_children("Weapon_*", "Button", true, false)
	_check(cards.size() == 8 and cards.filter(func(card: Button) -> bool: return not card.disabled).size() == 3, "after six waves three of them are open")
	(_game.hud.find_child("Weapon_daggers", true, false) as Button).pressed.emit()
	await _wait(4)
	_check(_blade.weapon == "daggers" and _blade.drawn and _progress.weapon == "daggers" and not paused, "a press takes one along")
	for id: String in Armory.ids():
		_blade.take(id)
		_blade.draw(true)
		await _frames(2)
		if _blade.blade.find_children("*", "MeshInstance3D", true, false).is_empty():
			_check(false, "%s has a shape" % id)
	_blade.draw(false)
	_check(not _blade.drawn, "it can be put away")

## One of them right in front of the runner, that stands still.
func _dummy() -> CenterWar.Fighter:
	var look := -_game.camera.view.global_basis.z
	look = Vector3(look.x, 0.0, look.z).normalized()
	var foe := _war._enlist(HollowCreature.Kind.BRUTE, _runner.global_position + look * 1.7)
	foe.life = 5000.0
	foe.full = 5000.0
	foe.stun = 99.0
	return foe

func _test_blows() -> void:
	await _go_there()
	_war.enter()
	await _until_stage(War.FIGHT, 8.0)
	# One that never comes, so that the wave is not over in between.
	_war._queue = [HollowCreature.Kind.LEECH]
	_war._due = 9999.0
	_war._clear_foes(true)
	HollowField.tame = true
	await _place(CenterLayout.at(Vector2(0.0, 18.0), 0.05))
	_game.camera.face(Vector3.FORWARD)
	await _frames(10)
	var wrong := []
	for id: String in Armory.ids():
		for heavy: bool in [false, true]:
			_blade.take(id)
			_blade.draw(true)
			await _place(CenterLayout.at(Vector2(0.0, 18.0), 0.05))
			await _frames(4)
			var foe := _dummy()
			_runner.stamina.refill() if _runner.stamina.has_method("refill") else null
			_blade.swing(heavy)
			for i in 110:
				await physics_frame
				if not _blade.busy():
					break
			if foe.life >= 5000.0:
				wrong.append("%s %s" % [id, "heavy" if heavy else "light"])
			_war._clear_foes(true)
	_check(wrong.is_empty(), "every weapon hits what is in front of it, light and heavy %s" % str(wrong))
	_blade.take("longsword")
	_blade.draw(true)
	HollowField.tame = false
	_game.magic.turn(true)
	_check(not _game.magic.active or not _blade.drawn, "a hand holds magic or a weapon, not both")
	_war.leave()
	_check(_war.stage == War.IDLE and _war.foes.is_empty(), "whoever leaves alone leaves a quiet field")

# --- Developer Tools ---

func _test_tools() -> void:
	_progress._apply_state(FOUR_CHAPTERS)
	_game.guide.refresh()
	await _place(_beside_guide())
	await _frames(20)
	_progress.save_now()
	var own := _progress._snapshot()
	var tools: DeveloperMode = _game.developer
	_game._practice(true)
	await _frames(4)
	tools.start_war(12)
	await _frames(6)
	_check(_journey.place == CenterLayout.ID and _war.wave == 12 and _war.taking_part(), "the tools start at any wave")
	tools.give_boosts(10)
	var sum := 0
	for id: String in _war.boosts.taken:
		sum += _war.boosts.level(id)
	_check(sum == 10, "with ten boosts")
	await _until_stage(War.FIGHT, 8.0)
	tools.call_fighter(HollowCreature.Kind.WARLORD)
	_check(_war.foes.values().any(func(foe: CenterWar.Fighter) -> bool: return foe.kind == HollowCreature.Kind.WARLORD), "a warlord on demand")
	tools.finish_war_wave()
	_check(await _until_stage(War.BREAK, 6.0), "and a wave that is over at once")
	_check(_center.best() == 999, "every weapon is open")
	DeveloperPage.tab = "Fights"
	_game._open_tools()
	await _wait(5)
	for name: String in ["War", "ClearWave", "Boosts", "EndWar", "Warlord"]:
		if _game.hud.find_child(name, true, false) == null:
			_check(false, "%s is on the page" % name)
	_game.resume()
	tools.end_war()
	await _until_stage(War.OVER, 6.0)
	_game._practice(false)
	await _frames(10)
	_check(_journey.place == IslandAtlas.HOME and _war.stage == War.IDLE, "turned off, everything is back")
	var now := _progress._snapshot()
	_check(now.get("center") == own.get("center") and _progress.war_runs == 0, "and nothing of it counts")
	_check(_blade.weapon == _progress.weapon and not _blade.drawn, "also not the weapon")
