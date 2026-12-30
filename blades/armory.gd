class_name Armory
extends RefCounted
## Every weapon a runner can carry. The models come from the Sunstep weapon
## library (assets/weapons), the swings from the Dawn animations
## (resources/strikes). A new weapon needs one entry here. Damage and the
## numbers next to it are for the hands of one runner, so friends never have to
## agree on them.

## Weapons that open up with the best wave somebody has reached at The Center.
const LIST := {
	"longsword": {"title": "Crownwatch", "kind": "Longsword", "opens": 0, "model": "steel_longsword", "tip": 1.12, "root": 0.28,
		"words": "Honest steel. Quick enough, strong enough, and it never surprises you.",
		"combo": ["light_01", "light_02", "light_03"], "pace": 1.25, "damage": 18.0, "reach": 2.6, "arc": 150.0, "push": 4.0,
		"heavy": "heavy_01", "heavy_pace": 1.7, "heavy_damage": 40.0, "heavy_arc": 170.0, "heavy_push": 8.0},
	"curved": {"title": "Vesper", "kind": "Curved blade", "opens": 3, "model": "curved_blade", "tip": 1.10, "root": 0.45,
		"words": "Made for running past somebody. Long cuts, one flowing into the next.",
		"combo": ["light_02", "light_alternate", "light_04"], "pace": 1.42, "damage": 16.0, "reach": 2.6, "arc": 175.0, "push": 2.5,
		"heavy": "charge_release", "heavy_pace": 1.15, "heavy_damage": 34.0, "heavy_arc": 190.0, "heavy_push": 6.0},
	"daggers": {"title": "Moonwake", "kind": "Twin daggers", "opens": 5, "model": "twin_daggers_right", "left": "twin_daggers_left", "tip": 0.50, "root": 0.20,
		"words": "Two of them, and you will need both. Fast, and dangerous to nobody who stays away.",
		"combo": ["light_alternate", "light_02", "light_alternate", "light_04"], "pace": 1.85, "damage": 11.5, "reach": 2.1, "arc": 140.0, "push": 1.5,
		"heavy": "star_spin", "heavy_pace": 2.0, "heavy_damage": 26.0, "heavy_arc": 360.0, "heavy_push": 5.0},
	"greatsword": {"title": "Bastion", "kind": "Greatsword", "opens": 8, "model": "greatsword", "tip": 1.45, "root": 0.44,
		"words": "Slow, and nobody asks twice. It clears the whole space in front of you.",
		"combo": ["light_03", "light_04"], "pace": 0.95, "damage": 30.0, "reach": 3.2, "arc": 185.0, "push": 7.0,
		"heavy": "heavy_02", "heavy_pace": 1.45, "heavy_damage": 66.0, "heavy_arc": 200.0, "heavy_push": 13.0},
	"knuckles": {"title": "Prismward", "kind": "Arcane knuckles", "opens": 10, "model": "arcane_knuckles", "left": "arcane_knuckles", "fist": true, "tip": 0.16, "root": 0.0,
		"words": "No blade at all. Everything you hit goes a long way.",
		"combo": ["light_alternate", "light_02", "light_01"], "pace": 1.7, "damage": 14.0, "reach": 2.0, "arc": 130.0, "push": 8.0,
		"heavy": "charge_release", "heavy_pace": 1.3, "heavy_damage": 36.0, "heavy_arc": 150.0, "heavy_push": 18.0},
	"axe": {"title": "Briarwake", "kind": "Battle axe", "opens": 13, "model": "battle_axe", "tip": 0.85, "root": 0.50,
		"words": "The weight is all at the end. Let it do the work.",
		"combo": ["light_01", "light_03"], "pace": 1.05, "damage": 27.0, "reach": 2.6, "arc": 160.0, "push": 6.0,
		"heavy": "heavy_01", "heavy_pace": 1.5, "heavy_damage": 62.0, "heavy_arc": 170.0, "heavy_push": 10.0},
	"warhammer": {"title": "Keystone", "kind": "Warhammer", "opens": 16, "model": "warhammer", "tip": 0.90, "root": 0.55,
		"words": "Its heavy blow is for the ground. Whoever stands on that ground finds out.",
		"combo": ["light_03", "light_01"], "pace": 0.90, "damage": 34.0, "reach": 2.7, "arc": 140.0, "push": 11.0,
		"heavy": "heavy_02", "heavy_pace": 1.35, "heavy_damage": 62.0, "heavy_arc": 360.0, "heavy_push": 16.0},
	"astral": {"title": "Aster Meridian", "kind": "Astral blade", "opens": 20, "model": "astral_blade", "tip": 1.30, "root": 0.42,
		"words": "It answers to the mark in your neck. Nobody knows who left it here.",
		"combo": ["light_01", "light_02", "light_04", "light_03"], "pace": 1.38, "damage": 24.0, "reach": 3.0, "arc": 175.0, "push": 5.0,
		"heavy": "star_spin", "heavy_pace": 1.8, "heavy_damage": 56.0, "heavy_arc": 360.0, "heavy_push": 9.0}
}
const PLUNGE := "jump_attack"
const EXTRA := ["sword_idle", "combat_run", "draw_sword", "victory", PLUNGE]

static var _clips := {}
static var _models := {}
static var _icons := {}
static var _moves: Array[String] = []

static func ids() -> Array:
	return LIST.keys()

static func has(id: String) -> bool:
	return LIST.has(id)

static func about(id: String) -> Dictionary:
	return LIST[id]

## Weapons travel between games as a number from 1. 0 means empty hands.
static func number(id: String) -> int:
	return LIST.keys().find(id) + 1

static func at(number: int) -> String:
	return LIST.keys()[number - 1] if number > 0 and number <= LIST.size() else ""

static func is_open(id: String, best_wave: int) -> bool:
	return has(id) and best_wave >= int(LIST[id].opens)

## What opened up by getting from one best wave to a better one.
static func opened_between(before: int, after: int) -> Array[String]:
	var found: Array[String] = []
	for id: String in LIST:
		if LIST[id].opens > before and LIST[id].opens <= after:
			found.append(id)
	return found

## Every swing there is, in the same order for everybody.
static func moves() -> Array[String]:
	if _moves.is_empty():
		for id: String in LIST:
			for name: String in LIST[id].combo + [LIST[id].heavy]:
				if not _moves.has(name):
					_moves.append(name)
		for name: String in EXTRA:
			_moves.append(name)
	return _moves

static func clip(name: String) -> StrikeClip:
	if not _clips.has(name):
		_clips[name] = load("res://resources/strikes/%s.res" % name)
	return _clips[name]

static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = load("res://assets/weapons/icons/%s.png" % id)
	return _icons[id]

## A model of the weapon, or null for an empty hand.
static func forge(id: String, left := false) -> Node3D:
	var model := str(LIST[id].get("left", "") if left else LIST[id].model)
	if model.is_empty():
		return null
	if not _models.has(model):
		_models[model] = load("res://assets/weapons/%s.glb" % model)
	return (_models[model] as PackedScene).instantiate()

## Loads everything while there is time for it.
static func prepare() -> void:
	for id: String in LIST:
		for side: bool in [false, true]:
			var piece := forge(id, side)
			if piece != null:
				piece.free()
		clip(LIST[id].heavy)
		for name: String in LIST[id].combo:
			clip(name)
	for name: String in EXTRA:
		clip(name)
