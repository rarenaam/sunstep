extends "res://tools/update_16_test.gd"
## 1.8: how fast a runner gets strong. Every level has to do something, no
## level may do too much, and later missions have to keep up.

func _run() -> void:
	_save_path = "user://update_18_test.json"
	_forget()
	await _begin_game()
	_war = _game.war
	_blade = _game.blade
	_center = _game.center
	_journey = _game.journey
	_test_levels()
	_test_weapons_grow()
	_test_later_missions()
	await _test_words()
	print("SUNSKIP 1.8 QA: %d passed, %d failed (%d checks)" % [_count - _failed, _failed, _count])
	paused = false
	_game.queue_free()
	_forget()
	for i in 30:
		await process_frame
	quit(0 if _failed == 0 else 1)

func _test_levels() -> void:
	var rules := _progress.magic.rules
	var fire := rules.find("fireball")
	var steady := true
	for level in range(1, rules.top_level):
		var more := fire.damage_at(level + 1) / fire.damage_at(level)
		steady = steady and more > 1.02 and more < 1.08
	_check(steady, "every level of magic makes the Fireball a little stronger")
	_check(fire.damage_at(10) < 20.0, "at level 10 one Fireball still is not enough for a Leech (%.1f)" % fire.damage_at(10))
	_check(fire.damage_at(rules.top_level) < 40.0, "and at the top not for a Gazer (%.1f)" % fire.damage_at(rules.top_level))
	var form := rules.find("astral_form") as MagicForm
	_check(fire.damage_at(form.mastery_level) * form.damage_factor > 40.0, "the fire of the Astral Form is")
	# A whole attack on Wellspring with nothing but magic.
	var magic := MagicMastery.new()
	magic.awaken()
	var event := 0
	for part: Array in [["leech", 22], ["gazer", 12], ["crystal", 5], ["herald_hit", 2], ["herald", 1]]:
		for i in part[1]:
			event += 1
			magic.award(str(event), part[0])
	_check(magic.level in [2, 3, 4], "one whole attack is worth a level or two (now at %d)" % magic.level)
	# A save from before, at the old top.
	magic.restore({"awakened": true, "level": 10, "xp": 0, "unlocked": ["fireball", "astral_form"]})
	magic.award("again", "herald")
	_check(magic.level == 10 and magic.xp > 0 and magic.owns("astral_form"), "a save at the old highest level goes on from there")

func _test_weapons_grow() -> void:
	var before := _progress.might()
	var stat: Dictionary = _progress._stats.mastery
	var level: int = stat.level
	stat.level = 12
	_check(_progress.might() > before and _progress.might() < 1.3, "weapons hit harder with Parkour Mastery (%.2f to %.2f)" % [before, _progress.might()])
	_check(is_equal_approx(_blade.might.call(), _progress.might()), "and the weapon in the hand knows it")
	stat.level = level

func _test_later_missions() -> void:
	var field: HollowField = _game.defense
	var own := field.level
	field.level = 1
	var early := field.toughness(Kind.LEECH)
	field.level = 10
	var later := field.toughness(Kind.LEECH)
	field.level = 500
	_check(later > early * 1.4 and field.toughness(Kind.LEECH) <= early * HollowField.MOST_HARDENING, "they get tougher, up to a point (%d, %d, %d)" % [early, later, field.toughness(Kind.LEECH)])
	field.level = own

func _test_words() -> void:
	_game.hud.on_magic_level(3)
	await _wait(4)
	var found := _game.hud.arcane.find_children("*", "Label", true, false).any(func(one: Label) -> bool: return "hits harder" in one.text)
	_check(found, "a new level says what it did")
