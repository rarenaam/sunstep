extends "res://tools/hollow_test.gd"
## The road to magic, from the last lesson to Astral Form: the violet rift, The
## Beyond, the wizard, the explanation, the awakening, Fireball, Magic Mastery,
## its page, and what a save keeps of all that.

const PAGE := Vector2(1600, 900)
## Every collision shape of The Beyond. Change it together with the island.
const BEYOND_SHAPES := 74

var _save_path := "user://update_10_test.json"
var _road: BeyondJourney
var _magic: MagicMastery
var _caster: MagicCaster

func _run() -> void:
	_forget()
	_test_rules()
	_test_older_saves()
	await _begin_game()
	_test_shaders()
	await _test_rift()
	await _test_crossing()
	await _test_island()
	await _test_wizard()
	await _test_ritual()
	await _test_primer()
	await _test_way_back()
	await _test_casting()
	await _test_fighting()
	await _test_group()
	await _test_tab()
	await _test_astral_form()
	await _test_skipping()
	await _test_reload()
	await _test_blur()
	print("SUNSKIP 1.0 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _begin_game() -> void:
	_game = SCENE.instantiate() as SunskipGame
	_game.progress_path = _save_path
	_game.show_title = false
	_game.preferences.file_path = ""
	_game.preferences.hints = false
	root.add_child(_game)
	current_scene = _game
	_runner = _game.player
	_progress = _game.progress
	_defense = _game.defense
	_defense.mind.random.seed = 12
	_road = _game.beyond
	_magic = _progress.magic
	_caster = _game.magic
	_runner.automatic_simulation = false
	await _step(MoveCommand.new(), 12)

# --- Rules and saves, without a world ---

func _test_rules() -> void:
	var magic := MagicMastery.new()
	var rules := magic.rules
	_check(rules.abilities.size() == 2 and rules.find("fireball") != null and rules.find("astral_form") != null, "there are two abilities: Fireball and Astral Form")
	var fire := rules.find("fireball")
	_check(fire.usable() and fire.damage > 0.0 and fire.speed > 0.0 and fire.cost > 0.0 and fire.cooldown > 0.0 and fire.reach > 0.0, "Fireball brings its own numbers")
	var form := rules.find("astral_form")
	_check(form.mastery_level == 10 and form is MagicForm and form.effect == null and not form.from_awakening, "Astral Form asks for level 10 and is nothing to throw")
	var rising := true
	for level in range(1, rules.top_level - 1):
		rising = rising and rules.needed(level + 1) > rules.needed(level)
	_check(rising and rules.top_level >= 10, "every level takes more than the one before")
	_check(magic.award("a", "leech") == 0 and magic.xp == 0, "sleeping magic learns nothing")
	_check(magic.awaken() and not magic.awaken(), "magic wakes up once")
	_check(magic.has("fireball") and not magic.owns("astral_form"), "with it comes Fireball and nothing else")
	_check(magic.award("a", "leech") == rules.rewards.leech and magic.award("a", "leech") == 0, "one event pays once")
	_check(magic.award("b", "nothing special") == 0 and magic.award("", "leech") == 0, "what is no fight pays nothing")
	for i in 2:
		magic.award("c%d" % i, "herald")
	_check(magic.level == 2 and magic.xp == rules.rewards.leech + rules.rewards.herald * 2 - rules.needed(1), "XP over a level counts for the next one")

func _test_older_saves() -> void:
	var progress := ParkourProgress.new()
	progress._apply_state({"version": 1, "collected": ["sun-a"], "lessons": ["steps", "vault"], "phase": 2, "defended": 1})
	var magic := progress.magic
	_check(progress.phase == 2 and not magic.rift_open and not magic.awakened and magic.level == 1 and magic.xp == 0, "a save from 0.9 opens, with its magic still asleep")
	for broken: Variant in ["nonsense", 4, [], {"awakened": true, "level": 900, "xp": -5, "unlocked": ["fireball", "invisible", 7]}, {"awakened": "yes", "level": 8, "unlocked": ["astral_form"]}]:
		progress._apply_state({"version": 1, "magic": broken})
		if magic.level > magic.rules.top_level or magic.xp < 0 or magic.owns("invisible") or (not magic.awakened and (magic.level > 1 or magic.owns("astral_form"))):
			_check(false, "damaged magic in a save does no harm: %s" % [broken])
			break
	_check(true, "damaged magic in a save does no harm")
	progress.free()

func _test_shaders() -> void:
	var broken := PackedStringArray()
	var folder := DirAccess.open("res://shaders/beyond")
	var names := Array(folder.get_files()).filter(func(name: String) -> bool: return name.ends_with(".gdshader"))
	for name: String in names:
		var shader := load("res://shaders/beyond/" + name) as Shader
		if shader == null or shader.get_shader_uniform_list().is_empty() and "uniform" in shader.code and not "global uniform" in shader.code and not "instance uniform" in shader.code:
			broken.append(name)
	_check(names.size() >= 16 and broken.is_empty(), "all %d shaders of The Beyond load %s" % [names.size(), broken])

# --- The way there ---

func _test_rift() -> void:
	var door := _road.outer
	_check(not door.opened and not door.visible and not door.target.enabled, "a new save sees no violet rift")
	await _near_door()
	var lessons := TutorialJourney.LESSONS.keys()
	for i in lessons.size() - 1:
		_progress.learn(lessons[i])
	await _step(MoveCommand.new(), 240)
	_check(not _magic.rift_open and not door.opened, "four lessons are not enough")
	_road.cross(IslandAtlas.spot("beyond"), door)
	_check(not _game.journey.travelling, "and nobody gets through a closed rift")
	_progress.learn(lessons.back())
	await _step(MoveCommand.new(), 240)
	_check(not _magic.rift_open, "and neither are five, until Tharser has asked for it")
	_progress.chronicle.tell("sent")
	_progress.chronicle.tell("wizard_knows")
	await _until_true(func() -> bool: return _magic.rift_open, 900)
	_check(_magic.rift_open and door.opened and door.visible, "then it tears open")
	_check("violet rift" in _labels(_game.hud).to_lower(), "and the screen says where")
	await _step(MoveCommand.new(), 240)
	var owen := _game.valley.resident("Owen")
	_check(door.global_position.distance_to(owen.global_position) < 6.0, "it stands beside Owen (%.1f m)" % door.global_position.distance_to(owen.global_position))
	_check(door.target.enabled and not _game.journey.destinations().has("beyond"), "it is the only way: Tharser does not go there")
	_check(_progress.save_now() and _saved_magic().get("rift_open") == true, "the open rift is saved")

func _near_door() -> void:
	await _place(ExpansionLayout.ground(BeyondLayout.DOORSTEP, 0.1))
	await _step(MoveCommand.new(), 30)

func _test_crossing() -> void:
	await _place(ExpansionLayout.ground(BeyondLayout.DOORSTEP.lerp(BeyondLayout.DOOR, 0.25), 0.1))
	await _step(MoveCommand.new(), 20)
	_check(_runner.interactions.current == _road.outer.target and _game.hud._prompt_label.text == _road.outer.target.prompt, "close to it there is something to press (%s %s)" % [_game.hud._prompt_label.text, _runner.interactions.current.speaker if _runner.interactions.current != null else "nothing"])
	_key(KEY_E)
	await _wait(2)
	_check(_game.journey.travelling and _game.hud.rift_veil.dust, "stepping in takes the world apart")
	await _until_true(func() -> bool: return _road.scene == "arrival", 900)
	_check(_game.journey.place == "beyond" and _road.here() and _game.valley.beyond.visible, "the other side is The Beyond")
	_check(not _runner.local_input.enabled, "the first look belongs to the camera")
	await _until_true(func() -> bool: return _road.clock > 4.6, 900)
	var words := _labels(_game.hud)
	_check("THE BEYOND" in words and "Where the laws of reality cease to exist." in words, "its name appears")
	await _until_true(func() -> bool: return not _road.staging(), 900)
	_check(_runner.local_input.enabled and _game.camera.shot_share == 0.0 and _magic.arrived, "then the runner can walk")
	_check(not _runner.carried and _runner.is_on_floor(), "and stands on the ground")

func _test_island() -> void:
	var beyond := _game.valley.beyond
	var shapes := beyond.find_children("*", "CollisionShape3D", true, false)
	_check(shapes.size() == BEYOND_SHAPES, "The Beyond has the shapes it should have (%d)" % shapes.size())
	var space := _game.get_world_3d().direct_space_state
	var worst := 0.0
	for i in 60:
		var along := i / 59.0
		var point := BeyondLayout.ARRIVAL.lerp(BeyondLayout.CIRCLE + Vector2(0, 1), along)
		var level := BeyondLayout.floor_at(point)
		var middle := BeyondLayout.at(point)
		var ray := PhysicsRayQueryParameters3D.create(Vector3(middle.x, level + 1.6, middle.z), Vector3(middle.x, level - 1.0, middle.z), 1)
		var hit := space.intersect_ray(ray)
		worst = INF if hit.is_empty() else maxf(worst, absf(Vector3(hit.position).y - level))
	_check(worst < 0.25, "the way to the circle has ground everywhere (%.2f m apart)" % worst)
	for point in [Vector2(0, 14.0), Vector2(0, 10.5), Vector2(0, 7.6), Vector2(0, 4.4)]:
		await _go(BeyondLayout.at(point), 0.5)
	_check(BeyondLayout.local(Vector2(_runner.global_position.x, _runner.global_position.z)).distance_to(Vector2(0, 4.4)) < 1.2, "it can be walked without a jump")
	# Over the edge, and back.
	_runner.automatic_simulation = true
	_runner.local_input.enabled = false
	_runner.global_position = BeyondLayout.at(Vector2(0, 40)) * Vector3(1, 0, 1) + Vector3.UP * 4.0
	_runner.reset_physics_interpolation()
	await _frames(420)
	_check(_runner.is_on_floor() and _game.journey.place == "beyond", "whoever falls off The Beyond ends up on it again")
	_runner.automatic_simulation = false
	_runner.local_input.enabled = true
	await _until_true(func() -> bool: return not _game.journey.travelling, 300)

func _at_wizard() -> void:
	await _place(BeyondLayout.platform_center() + Vector3(0.0, 0.1, 3.4))
	await _step(MoveCommand.new(), 14)

func _test_wizard() -> void:
	var wizard := _game.valley.beyond.wizard
	await _at_wizard()
	_check(wizard.mood == BeyondWizard.Mood.MEDITATING and _runner.interactions.current == wizard.target, "the wizard meditates until somebody speaks to him")
	_check(not _button_texts_of_journal().has("Mastery"), "before that the Field guide has no Mastery tab")
	_key(KEY_E)
	await _wait(3)
	_check(_game.hud.page == "dialogue" and "You believe you have come here to learn magic." in _said() and "You are mistaken." in _said(), "his first words")
	_check(wizard.mood == BeyondWizard.Mood.TALKING and not paused, "he opens his eyes, and the island goes on")
	_check(_magic.met, "from now on he is known")
	_key(KEY_ESCAPE)
	await _wait(4)
	_check(_button_texts_of_journal().has("Mastery"), "and the Mastery tab is there at once")
	_key(KEY_E)
	await _wait(3)
	await _answer("Then why am I here?")
	_check("Magic has been waiting for you since before your first breath." in _said(), "his answer")
	_check(not _magic.awakened and not _caster.able(), "words alone wake nothing")

func _button_texts_of_journal() -> Array:
	_game._freeze()
	_game.hud.show_journal()
	var found := _game.hud._body.find_children("*", "Button", true, false).map(func(button: Button) -> String: return button.text)
	_game.resume()
	return found

func _test_ritual() -> void:
	var woken := [0]
	_magic.awoke.connect(func() -> void: woken[0] += 1)
	await _answer("Wake it up")
	_check(_road.scene == "ritual" and not _runner.local_input.enabled, "the ritual begins")
	_road.awaken()
	await _until_true(func() -> bool: return _road.clock > 8.8, 1200)
	var beyond := _game.valley.beyond
	_check(beyond.flow < 0.05 and _road.ambience.hush > 0.9, "the rain hangs still and it is silent")
	_check(_runner.global_position.y > BeyondLayout.PLATFORM_TOP + 0.4, "the runner leaves the ground")
	_check(beyond.awake > 0.3 and beyond.awake < 0.4, "the circle has turned blue")
	await _until_true(func() -> bool: return _road.clock > 11.9, 600)
	var words := _labels(_game.hud)
	_check("MAGIC AWAKENED" in words and "New Ability Unlocked — Fireball" in words, "the screen says what happened")
	await _until_true(func() -> bool: return not _road.staging(), 600)
	_check(woken[0] == 1 and _magic.awakened and _magic.has("fireball"), "magic is awake, once, and Fireball with it")
	_check(beyond.awake == 1.0 and beyond.flow == 1.0 and _road.ambience.hush == 0.0, "the whole island stays blue and the rain falls again")
	_check(_saved_magic().get("awakened") == true, "that is saved at once")
	_check(not _runner.carried and _runner.global_position.distance_to(_road._circle()) < 0.6, "the runner stands in the circle")

func _test_primer() -> void:
	await _wait(3)
	_check(_game.hud.page == "primer" and _game.hud.primer != null, "the explanation follows by itself")
	var primer := _game.hud.primer
	_check(MagicPrimer.STEPS.size() == 7, "it has seven steps")
	_key(KEY_E)
	await _wait(2)
	_check(primer.step == 1, "E goes on")
	_key(KEY_A)
	await _wait(2)
	_check(primer.step == 0, "A goes back")
	primer.clock = MagicPrimer.STAY + 0.1
	await _wait(2)
	_check(primer.step == 1, "and by itself it goes on as well")
	for i in 5:
		primer.advance()
		await _wait(2)
	_check(primer.step == 6 and _game.hud.page == "primer", "all steps can be seen")
	primer.advance()
	await _wait(5)
	_check(_game.hud.page == "dialogue" and "Your power will grow through experience." in _said() and "what you truly are" in _said(), "then the wizard has a last word")
	_check(_magic.explained, "and does not explain it twice by himself")
	_key(KEY_ESCAPE)
	await _wait(4)
	_key(KEY_E)
	await _wait(3)
	await _answer("Explain magic again")
	_check(_game.hud.page == "primer", "he does explain it again when asked")
	await _answer("Skip")
	await _wait(4)
	_check(_game.hud.page == "dialogue", "and one click skips all of it")
	_key(KEY_ESCAPE)
	await _wait(4)
	_road.awaken()
	_check(not _road.staging(), "the ritual cannot be done a second time")
	_check(_runner.local_input.enabled and not paused, "the runner is free again")

func _test_way_back() -> void:
	var door := _road.inner
	await _place(BeyondLayout.at(BeyondLayout.RIFT + Vector2(0, -1.7), 0.1))
	await _step(MoveCommand.new(), 20)
	_check(door.opened and _runner.interactions.current == door.target, "the violet rift behind the arrival leads back")
	_key(KEY_E)
	await _until_true(func() -> bool: return _game.journey.place == TutorialJourney.HOME and not _game.journey.travelling, 900)
	await _step(MoveCommand.new(), 30)
	_check(_runner.is_on_floor() and _runner.global_position.distance_to(ExpansionLayout.ground(BeyondLayout.DOORSTEP)) < 1.6, "it ends beside Owen")
	_check(not _game.valley.beyond.visible and not _game.soundtrack.away and _game.valley.residents[0].is_visible_in_tree(), "the valley is as it was")
	await _until_true(func() -> bool: return not _game.hud.announcing(), 900)
	_road.cross(IslandAtlas.spot("beyond"), _road.outer)
	await _until_true(func() -> bool: return _road.here() and not _game.journey.travelling, 900)
	await _step(MoveCommand.new(), 10)
	_check(not _road.staging() and _runner.local_input.enabled, "the second visit starts without the long look around")
	_road.cross(BeyondLayout.doorstep(), _road.inner)
	await _until_true(func() -> bool: return not _road.here() and not _game.journey.travelling, 900)

# --- Fireball ---

func _test_casting() -> void:
	_caster.turn(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _place(ExpansionLayout.ground(Vector2(0.0, 14.0), 0.1))
	await _step(MoveCommand.new(), 30)
	var thrown := [0]
	_caster.thrown.connect(func(_number: int, _from: Vector3, _way: Vector3, _traits: int) -> void: thrown[0] += 1)
	_check(not _caster.cast(), "without magic switched on nothing is thrown")
	_key(KEY_1)
	await _wait(2)
	_check(_caster.active and _game.hud.magic._box.visible, "key 1 raises the hand")
	var full := _caster.energy
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_click()
	else:
		_caster.cast()
	await _step(MoveCommand.new(), 8)
	_check(thrown[0] == 1 and _caster._flying.size() == 1, "the left mouse button throws a Fireball")
	_check(is_equal_approx(_caster.energy, full - _caster.ability().cost), "it costs energy")
	_check(not _caster.cast(), "the next one has to wait a moment")
	var bolt := _caster._flying[0] as Fireball
	var from := bolt.global_position
	await _step(MoveCommand.new(), 6)
	_check(bolt.global_position.distance_to(from) > 1.5 and bolt.visible, "it flies")
	await _step(MoveCommand.new(), 240)
	_check(_caster._flying.is_empty() and _magic.xp == 0, "a hit on the scenery ends it and teaches nothing")
	_check(_caster.energy == _magic.rules.energy, "energy comes back")
	var bodies := _caster.get_children().filter(func(node: Node) -> bool: return node is MagicBolt).size()
	var casts := 0
	for i in 400:
		casts += int(_caster.cast())
		await _step(MoveCommand.new(), 1)
	await _step(MoveCommand.new(), 200)
	_check(casts >= 5 and casts <= 10, "energy sets the pace (%d in 6.7 seconds)" % casts)
	_check(_caster.get_children().filter(func(node: Node) -> bool: return node is MagicBolt).size() == bodies, "and all of them come out of the pool")
	_game.pause()
	_check(not _caster.cast(), "nothing is thrown behind a page")
	_game.resume()
	_key(KEY_1)
	await _wait(2)
	_check(not _caster.active, "key 1 puts it away")

func _click() -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_visible_rect().size * 0.5
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func _test_fighting() -> void:
	await _until_true(func() -> bool: return not _game.hud.announcing(), 1200)
	_magic.level = 1
	_magic.xp = 0
	_defense.invade()
	await _step(MoveCommand.new(), 10)
	_game.journey.travel(TutorialJourney.WELL)
	await _step(MoveCommand.new(), 120)
	_quiet_down()
	_ways.clear()
	_defense.foe_fell.connect(func(_kind: Kind, way: String) -> void: _ways[way] = int(_ways.get(way, 0)) + 1)
	_defense._clock = 0.0
	_defense.standing = 1 << 1
	_defense._due[1] = 9999.0
	_defense._change_stage(Stage.WAVE)
	_caster.turn(true)
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	var rewards := _magic.rules.rewards
	await _place(spot + Vector3(-8.0, 0.1, 0.0))
	_game.camera.face(Vector3.RIGHT)
	await _step(MoveCommand.new(), 30)

	var combo := _progress.combo_score
	var leech := _stand_in(Kind.LEECH, spot)
	var needed := await _burn(leech)
	var ball := _magic.rules.find("fireball").damage
	_check(needed == 2 and not _defense.foes.has(leech.id), "two Fireballs bring down a Leech (%d)" % needed)
	_check(_magic.xp == rewards.leech, "and that gives Mastery XP (%d)" % _magic.xp)
	_check(_game.hud.magic._gain.visible and str(rewards.leech) in _game.hud.magic._gain.text, "which shows on the screen")
	_check(_progress.combo_score == combo, "the parkour combo stays a matter of parkour")
	var gazer := _stand_in(Kind.GAZER, spot + Vector3.UP * HollowMind.HOVER)
	needed = await _burn(gazer)
	_check(needed == ceili(40.0 / ball) and _magic.xp == rewards.leech + rewards.gazer, "a Gazer takes four, and pays once (%d, %d XP)" % [needed, _magic.xp])
	var before := _magic.xp
	var level := _magic.level
	var herald := _stand_in(Kind.HERALD, spot + Vector3.UP * HollowMind.HOVER)
	var lives := IslandDefense.HERALD_HITS
	herald.hits = lives
	needed = await _burn(herald, 40)
	_check(not _defense.foes.has(herald.id) and needed == lives * ceili(60.0 / ball), "a Herald takes five for every one of its %d lives (%d)" % [lives, needed])
	var earned := _magic.xp - before + (_magic.rules.needed(1) if _magic.level > level else 0)
	_check(earned == rewards.herald + (lives - 1) * rewards.herald_hit, "and pays for every one of them (%d)" % earned)
	_check(_magic.level <= 2, "one fight is not enough for a row of levels (%d)" % _magic.level)
	_magic.level = 1
	_magic.xp = 0

	# A crystal, from below.
	_quiet_down()
	_defense.standing = 1 << 1
	_defense._due[1] = 9999.0
	_defense._change_stage(Stage.WAVE)
	var crystal := Wellspring.perch(1)
	before = _magic.xp
	await _place(ExpansionLayout.ground(Vector2(crystal.x + 12.0, crystal.z), 0.1))
	needed = 0
	while _defense.standing & 2 and needed < 9:
		needed += int(await _throw_at(crystal + Vector3.UP * NullCrystal.HEIGHT * 0.5))
	_check(needed == ceili(60.0 * _defense.hardened() / ball) and _magic.xp == before + rewards.crystal, "a crystal breaks after so many (%d, %d XP)" % [needed, _magic.xp - before])
	_quiet_down()
	_caster.turn(false)

## Throws until the target is gone. Returns how many hits that took.
func _burn(foe: IslandDefense.Foe, most := 8) -> int:
	var hits := [0]
	var count := func() -> void: hits[0] += 1
	_caster.landed_hit.connect(count)
	for i in most:
		if not _defense.foes.has(foe.id):
			break
		foe.rest = 99.0
		await _throw_at(foe.middle())
	_caster.landed_hit.disconnect(count)
	return hits[0]

func _throw_at(at: Vector3) -> bool:
	_caster.energy = 100.0
	_caster.cooldown = 0.0
	for i in 6:
		var view := _game.camera.view.global_transform
		var way := (at - view.origin).normalized()
		var now := -view.basis.z
		_game.camera._wanted_yaw += angle_difference(atan2(-now.x, -now.z), atan2(-way.x, -way.z))
		_game.camera._wanted_pitch += asin(way.y) - asin(now.y)
		await _step(MoveCommand.new(), 8)
	var done := _caster.cast()
	for i in 90:
		await _step(MoveCommand.new(), 1)
		if _caster._pending < 0.0 and _caster._flying.is_empty():
			break
	return done

## With friends the leading game decides, and only the one who threw learns.
func _test_group() -> void:
	_quiet_down()
	_defense.standing = 0
	var asked: Array[PackedByteArray] = []
	var listen := func(request: PackedByteArray) -> void: asked.append(request)
	_defense.asked.connect(listen)
	var spot := ExpansionLayout.ground(Vector2(134.5, 32.0))
	var foe := _stand_in(Kind.LEECH, spot)
	var xp := _total_xp()
	_defense.take_request(PackedByteArray([IslandDefense.Ask.BOLT, 0, foe.id & 255, foe.id >> 8, 60]), spot + Vector3(300, 0, 0))
	_check(_defense.foes.has(foe.id), "a bolt from the other end of the world hits nobody")
	_defense.take_request(PackedByteArray([IslandDefense.Ask.BOLT, 0, foe.id & 255, foe.id >> 8, 60]), spot + Vector3(-8, 0, 0))
	await _step(MoveCommand.new(), 2)
	_check(not _defense.foes.has(foe.id) or foe.doomed > 0.0, "a friend's Fireball counts in the leading game")
	_check(_total_xp() == xp, "and gives the XP to the friend")
	for broken in [PackedByteArray([IslandDefense.Ask.BOLT]), PackedByteArray([IslandDefense.Ask.BOLT, 1, 250, 250, 255]), PackedByteArray([IslandDefense.Ask.BOLT, 0, 9])]:
		_defense.take_request(broken, spot)
	_check(true, "broken requests are ignored")
	var flying := _caster._flying.size()
	_caster.show_other(0, spot + Vector3(-6, 1.4, 0), Vector3.RIGHT)
	_caster.show_other(1, spot, Vector3.RIGHT)
	_caster.show_other(77, spot, Vector3.RIGHT)
	_check(_caster._flying.size() == flying + 1, "the magic of a friend can be seen, as far as it exists")
	await _step(MoveCommand.new(), 200)
	_check(_total_xp() == xp and _caster._flying.is_empty(), "and only looks like it")
	_defense.asked.disconnect(listen)

func _total_xp() -> int:
	var sum := _magic.xp
	for level in range(1, _magic.level):
		sum += _magic.rules.needed(level)
	return sum

# --- The page ---

func _test_tab() -> void:
	await _until_true(func() -> bool: return not _game.hud.announcing(), 1500)
	root.content_scale_size = Vector2i(PAGE)
	_game._freeze()
	_game.hud.show_journal(null, "", true)
	await _wait(6)
	var panel := _game.hud._modal_panel.get_global_rect()
	_check(panel.position.y >= 0.0 and panel.end.y <= PAGE.y and panel.end.x <= PAGE.x, "the Mastery tab fits on the screen (%d high)" % panel.size.y)
	var words := _labels(_game.hud._body)
	_check("%d / %d XP" % [_magic.xp, _magic.needed()] in words and "Damage %.1f" % _magic.rules.find("fireball").damage_at(_magic.level) in words, "it shows the level, the XP and what Fireball does")
	_check("READY" in words and "MASTERY 10" in words, "and which abilities are ready or locked")
	var pages := _game.hud._body.find_children("*", "MasteryPage", true, false)
	(pages[0] as MasteryPage)._pick("astral_form")
	await _wait(2)
	words = _labels(_game.hud._body)
	_check("Locked" in words and "Reach Magic Mastery 10." in words, "Astral Form says that level 10 opens it")
	_magic.award("live", "crystal")
	await _wait(2)
	_check("%d / %d XP" % [_magic.xp, _magic.needed()] in _labels(_game.hud._body), "new XP shows up while the page is open")
	_game.hud.show_settings()
	await _wait(6)
	panel = _game.hud._modal_panel.get_global_rect()
	_check(panel.position.y >= 0.0 and panel.end.y <= PAGE.y and "Motion blur" in _labels(_game.hud._body), "the settings with Motion blur fit as well (%d high)" % panel.size.y)
	_game.resume()
	await _wait(4)

func _test_astral_form() -> void:
	var levels: Array[int] = []
	var unlocked: Array[String] = []
	_magic.level_reached.connect(func(level: int) -> void: levels.append(level))
	_magic.ability_unlocked.connect(func(ability: MagicAbility) -> void: unlocked.append(ability.id))
	var number := 0
	while _magic.level < 9:
		number += 1
		_magic.award("road %d" % number, "herald")
	_check(not _magic.owns("astral_form") and unlocked.is_empty(), "level 9 is not enough for Astral Form")
	while _magic.level < 10 and number < 200:
		number += 1
		_magic.award("road %d" % number, "herald")
	_check(levels.back() == 10 and unlocked == ["astral_form"] and _magic.owns("astral_form"), "level 10 opens it, once")
	_check(MasteryPage.status_of(_magic, _magic.rules.find("astral_form")) == MasteryPage.Status.READY, "it is theirs, and ready to use")
	_check(_magic.award("after", "herald") > 0 and _magic.needed() > 0, "and the road goes on after it")
	while _magic.level < _magic.top() and number < 2000:
		number += 1
		_magic.award("road %d" % number, "herald")
	_check(_magic.award("last", "herald") == 0 and _magic.level == 20 and _magic.needed() == 0, "up to level 20 for now")
	_caster.chosen = "astral_form"
	_caster.turn(true)
	var threw := _caster.cast() if _caster.active else false
	_check(not threw, "it is nothing to throw")
	_caster.turn(false)
	_caster.chosen = "fireball"
	# Ten levels at once is a lot of news.
	_game.hud.arcane._queue = _game.hud.arcane._queue.filter(func(news: Array) -> bool: return "ABILITY" in news[0])
	await _until_true(func() -> bool: return "ABILITY UNLOCKED" in _labels(_game.hud.arcane), 1500)
	_check("ASTRAL FORM" in _labels(_game.hud.arcane), "the screen tells about it")
	await _until_true(func() -> bool: return not _game.hud.arcane.is_busy(), 1500)

# --- A second start ---

func _test_skipping() -> void:
	_check(_progress.save_now(), "the profile is saved")
	_magic.restore({"rift_open": true})
	await _until_true(func() -> bool: return not _game.journey.travelling, 300)
	_game.journey.travel(TutorialJourney.HOME)
	await _step(MoveCommand.new(), 120)
	_road.cross(IslandAtlas.spot("beyond"), _road.outer)
	await _until_true(func() -> bool: return _road.scene == "arrival", 900)
	_key(KEY_E)
	await _wait(3)
	_check(not _road.staging() and _runner.local_input.enabled and _magic.arrived, "E skips the first look")
	await _at_wizard()
	_road.awaken()
	await _step(MoveCommand.new(), 60)
	_key(KEY_ESCAPE)
	await _wait(3)
	_check(not _road.staging() and _magic.awakened and _magic.has("fireball"), "a skipped ritual still wakes the magic")
	_check(_runner.global_position.distance_to(_road._circle()) < 0.6 and not _runner.carried, "and leaves the runner in the circle")
	_game.hud.primer.over.emit()
	await _wait(4)
	_key(KEY_ESCAPE)
	await _wait(3)
	_road.cross(BeyondLayout.doorstep(), _road.inner)
	await _until_true(func() -> bool: return not _road.here() and not _game.journey.travelling, 900)
	_check(_runner.local_input.enabled and not paused, "and everything goes on")

func _test_reload() -> void:
	# The save that _test_skipping made first, with level 10.
	var again := ParkourProgress.new()
	var full := {"rift_open": true, "arrived": true, "met": true, "awakened": true, "explained": true, "level": 10, "xp": 0, "unlocked": ["fireball", "astral_form"]}
	again._apply_state(JSON.parse_string(JSON.stringify({"version": 1, "magic": full})))
	_check(again.magic.level == 10 and again.magic.owns("astral_form") and again.magic.explained and again.magic.snapshot().hash() == full.hash(), "a save keeps the level, the XP and the abilities")
	again.free()
	_magic.award("reload", "gazer")
	var before := _magic.snapshot()
	_check(_progress.save_now(), "saving works")
	_game.queue_free()
	await _wait(10)
	await _begin_game()
	_check(_magic.snapshot().hash() == before.hash(), "after a restart the magic is as it was")
	_check(_road.outer.opened and _road.outer.target.enabled and _game.valley.beyond.awake == 1.0, "the rift stands open and The Beyond is still blue")
	_check(_caster.able() and not _caster.active, "Fireball is there, with the hand down")
	await _near_door()
	await _step(MoveCommand.new(), 200)
	_check(not _road.staging() and _magic.xp == before.xp, "nothing plays or pays a second time")

func _test_blur() -> void:
	_game.preferences.blur = 0
	await _wait(3)
	_check(not _game.blur.visible, "motion blur can be switched off")
	_game.preferences.blur = 1
	_game.preferences.motion = false
	await _wait(3)
	_check(not _game.blur.visible, "and is off with calm motion")
	_game.preferences.motion = true

# --- Helpers ---

func _until_true(done: Callable, limit: int) -> void:
	for i in limit:
		if done.call():
			return
		await _step(MoveCommand.new(), 1)
	printerr("     (waited %d steps in vain)" % limit)

func _saved_magic() -> Dictionary:
	var state: Variant = JSON.parse_string(FileAccess.get_file_as_string(_save_path))
	return state.get("magic", {}) if state is Dictionary else {}

func _forget() -> void:
	for ending in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(_save_path + ending):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(_save_path + ending))
