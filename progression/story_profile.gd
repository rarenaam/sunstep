class_name StoryProfile
extends RefCounted
## Saves that the Developer Tools make up on the spot: somebody who did
## everything before one step of the story, and nothing after it. Storyline
## says which steps there are, this says what each of them leaves behind.

## What a runner usually has when a chapter begins: the level of the body, of
## Parkour Mastery and of magic, then suns, medals, missions and the phase.
const USUAL := {
	1: [1, 1, 1, 0, 0, 0, 1], 2: [1, 1, 1, 1, 0, 0, 1], 3: [2, 3, 1, 2, 0, 0, 1],
	4: [3, 4, 3, 2, 1, 2, 1], 5: [4, 6, 6, 6, 1, 4, 2], 6: [5, 8, 6, 11, 2, 5, 3]
}
const SUNS := ["plaza-garden", "mill-bench", "brook-stones", "school-hops", "forest-first-gap", "east-training", "store-canopy", "lodge-roof",
	"mill-awning", "forest-canopy", "school-boardwalk", "brook-footbridge", "cottage-roof", "forest-hidden-path", "east-wall-top", "east-sky-gap", "sun-ridge"]
const MEDALS := {"speed": {"value": 8.4, "rating": "silver"}, "precision": {"value": 12.6, "rating": "silver"}, "freestyle": {"value": 460.0, "rating": "bronze"}}
## Where a step begins: an island and one of its landing spots. The others
## begin beside Tharser in Willow Run.
const PLACES := {"lessons": ["dawn", 0], "wizard": ["beyond", 0], "anchor": ["willow", 2], "well": ["wellspring", 0],
	"lantern": ["willow", 2], "shards": ["willow", 2], "gate_vi": ["anchor", 0], "owen_vi": ["anchor", 0]}

## Somebody who has never played.
static func fresh() -> Dictionary:
	return {"version": ParkourProgress.VERSION, "hints": [], "chronicle": {"told": ["chapter_1"]}}

static func spot(id: String) -> IslandAtlas.Spot:
	var where: Array = PLACES.get(id, ["willow", 0])
	return IslandAtlas.spot(where[0], where[1])

static func chapter_of(line: Storyline, id: String) -> Storyline.Chapter:
	for chapter in line.chapters:
		for step in chapter.steps:
			if step.id == id:
				return chapter
	return null

## A save in which this step is the next one.
static func before(line: Storyline, id: String) -> Dictionary:
	var save := fresh()
	var goal := chapter_of(line, id)
	if goal == null:
		return save
	for chapter in line.chapters:
		if chapter != goal and (chapter.alongside or chapter.number > goal.number):
			continue
		for step in chapter.steps:
			if step.id == id:
				_grow(save, goal.number)
				if goal.alongside:
					_part(save, "chronicle").following = goal.number
				return save
			_tell(save, "chapter_%d" % chapter.number)
			finish(save, step.id)
	return save

## Adds what somebody has after a step, and changes nothing else.
static func finish(save: Dictionary, id: String) -> void:
	var magic := _part(save, "magic")
	match id:
		"home":
			_tell(save, "home")
			_tell(save, "chosen")
		"meet":
			save.met_guide = true
			_visit(save, "willow")
		"dawn":
			_visit(save, "dawn")
		"lessons":
			_visit(save, "dawn")
			for lesson: String in TutorialJourney.LESSONS:
				_add(save, "lessons", lesson)
			for hint: String in FieldHints.BASICS:
				_add(save, "hints", hint)
			_level(save, "mastery", 2)
			_note(save, "school")
		"sent":
			_tell(save, "sent")
		"violet":
			magic.rift_open = true
			magic.arrived = true
			_visit(save, "beyond")
		"wizard":
			_wake_magic(save)
			_tell(save, "wizard_knows")
		"pieces":
			_wake_magic(save)
			_tell(save, "pieces")
			_add(save, "hints", "drift_told")
		"mission":
			_wake_magic(save)
			_missions(save, 1)
		"owen":
			_add(save, "story", "owen_silent")
			_add(save, "story", "owen_birds")
		"anchor":
			for island: String in ["forest", "anchor"]:
				_visit(save, island)
			_add(save, "story", "anchor")
		"gate":
			_add(save, "story", "anchor")
			_add(save, "story", "tharser_gate")
		"wake":
			_suns(save, 3)
			_phase(save, 2)
		"well":
			_visit(save, "wellspring")
			save.defended = maxi(1, int(save.get("defended", 0)))
			_note(save, "wellspring", {"level": 1, "count": save.defended})
		"hunt":
			_add(save, "story", "hollow_hunt")
		"grow":
			_wake_magic(save)
			magic.level = 10
			magic.xp = 0
		"form":
			_wake_magic(save)
			magic.level = 10
			magic.xp = 0
			_tell(save, "flew")
			_add(save, "hints", "astral")
		"lantern":
			_tell(save, "vi_lantern")
		"shards":
			for place: String in TruthJourney.PLACES:
				_tell(save, place)
				_add(save, "story", MemoryPlace.PLACES[place].old)
				_add(save, "story", MemoryPlace.PLACES[place].echo)
		"gate_vi":
			_tell(save, "vi_seen")
			_add(save, "story", "owen_back")
			_add(save, "story", "truth_held")
		"owen_vi":
			_tell(save, "vi_owen")
		"tharser_vi":
			_tell(save, "vi_tharser")
			_add(save, "story", "truth_list")
		"choice":
			_tell(save, "vi_told")

# --- Parts of a save ---

static func _part(save: Dictionary, id: String) -> Dictionary:
	if not save.get(id) is Dictionary:
		save[id] = {}
	return save[id]

static func _list(save: Dictionary, id: String) -> Array:
	if not save.get(id) is Array:
		save[id] = []
	return save[id]

static func _add(save: Dictionary, id: String, what: Variant) -> void:
	if not what in _list(save, id):
		save[id].append(what)

static func _visit(save: Dictionary, island: String) -> void:
	_add(save, "visited", island)

static func _tell(save: Dictionary, id: String) -> void:
	_add(_part(save, "chronicle"), "told", id)

static func _note(save: Dictionary, id: String, details := {}) -> void:
	var chronicle := _part(save, "chronicle")
	chronicle.count = int(chronicle.get("count", 0)) + 1
	var deed: Dictionary = details.duplicate()
	deed.id = id
	deed.n = chronicle.count
	_list(chronicle, "deeds").append(deed)

static func _level(save: Dictionary, stat: String, level: int) -> void:
	var stats := _part(save, "stats")
	if int(_part(stats, stat).get("level", 1)) < level:
		stats[stat] = {"level": level, "xp": 0}

static func _wake_magic(save: Dictionary) -> void:
	var magic := _part(save, "magic")
	if magic.get("awakened") != true:
		_note(save, "magic")
	for what: String in ["rift_open", "arrived", "met", "awakened", "explained"]:
		magic[what] = true
	_visit(save, "beyond")

static func _suns(save: Dictionary, count: int) -> void:
	for id: String in SUNS:
		if _list(save, "collected").size() >= count:
			return
		_add(save, "collected", id)

static func _phase(save: Dictionary, phase: int) -> void:
	if int(save.get("phase", 1)) >= phase:
		return
	save.phase = phase
	for number in range(2, phase + 1):
		for id: String in AstralPath.info(number).get("gifts", []):
			_add(save, "unlocked", id)
	_note(save, "phase", {"level": phase})

static func _missions(save: Dictionary, count: int) -> void:
	var missions := _part(save, "missions")
	var pieces := _list(_part(save, "chronicle"), "pieces")
	while int(missions.get("done", 0)) < count:
		var number := int(missions.get("done", 0)) + 1
		var land: String = Chronicle.LANDS[(number - 1) % Chronicle.LANDS.size()]
		missions.done = number
		missions.level = maxi(number + 1, int(missions.get("level", 1)))
		missions.stars = int(missions.get("stars", 0)) + 2
		pieces.append(land)
		_note(save, "mission", {"level": number, "title": "A piece of the world", "land": land, "goal": 0, "stars": 2, "falls": 2, "hits": 1})

## Raises whatever is still below the usual for a chapter.
static func _grow(save: Dictionary, chapter: int) -> void:
	var usual: Array = USUAL[chapter]
	for stat: String in ["speed", "jump_power", "agility", "endurance"]:
		_level(save, stat, usual[0])
	_level(save, "mastery", usual[1])
	var magic := _part(save, "magic")
	if magic.get("awakened") == true:
		magic.level = maxi(usual[2], int(magic.get("level", 1)))
	_suns(save, usual[3])
	var records := _part(save, "records")
	for id: String in MEDALS:
		if records.size() < usual[4]:
			records[id] = MEDALS[id].duplicate()
	if usual[5] > 0:
		_missions(save, usual[5])
	_phase(save, usual[6])
