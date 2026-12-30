class_name Chronicle
extends RefCounted
## What has happened in the story: moments that come once, what the runner did
## lately, and which pieces of the broken world came home. The people of Willow
## Run talk about it (see VillageNews).

signal changed
## The runner did something worth talking about.
signal noted(deed: Dictionary)

## So many deeds are remembered, and so many pieces show their land in the sky.
const KEPT := 8
const PIECES := 18
const DEEDS := ["school", "phase", "magic", "mastery", "mission", "gave_up", "wellspring", "well_lost", "trial", "suns"]
const LANDS := ["meadow", "autumn", "pines", "blossom", "dusk"]
const NUMBERS := ["level", "stars", "falls", "hits", "goal", "count"]
const WORDS := ["land", "title", "rating"]

## Moments that have been, such as "home": the evening it all began.
var told := {}
## The newest one comes last. Each has an "id", a number "n" and some details.
var deeds: Array[Dictionary] = []
var count := 0
## Up to which deed each villager has said something: name to number.
var heard := {}
## The number of the newest deed when Owen last told a memory.
var last_memory := 0
## The lands of the pieces that came home, oldest first.
var pieces: Array[String] = []
## The chapter somebody chose to follow, or 0 for the one that comes first.
var following := 0
## Trying things out changes nothing.
var practice := false

## Returns true the first time.
func tell(id: String) -> bool:
	if told.has(id):
		return false
	if not practice:
		told[id] = true
		changed.emit()
	return true

func has(id: String) -> bool:
	return told.has(id)

func follow(chapter: int) -> void:
	if not practice and following != chapter:
		following = chapter
		changed.emit()

func note(id: String, details := {}) -> void:
	if practice or not id in DEEDS:
		return
	count += 1
	var deed := details.duplicate()
	deed.id = id
	deed.n = count
	deeds.append(deed)
	if deeds.size() > KEPT:
		deeds.pop_front()
	changed.emit()
	noted.emit(deed)

## The newest thing this villager has not talked about yet, or nothing.
func news_for(who: String, understood: Callable) -> Dictionary:
	for i in range(deeds.size() - 1, -1, -1):
		var deed := deeds[i]
		if int(deed.n) <= int(heard.get(who, 0)):
			break
		if understood.call(deed):
			return deed
	return {}

## From here on only what is newer counts as news.
func hear(who: String) -> void:
	if not practice and int(heard.get(who, 0)) < count:
		heard[who] = count
		changed.emit()

## Owen said something about the past. The next time takes something new.
func remembered() -> void:
	if not practice:
		last_memory = count
		changed.emit()

func bring_home(land: String) -> void:
	if practice:
		return
	pieces.append(land)
	if pieces.size() > PIECES:
		pieces.pop_front()
	changed.emit()

func snapshot() -> Dictionary:
	return {"told": told.keys(), "deeds": deeds.duplicate(true), "count": count, "heard": heard.duplicate(),
		"last_memory": last_memory, "pieces": pieces.duplicate(), "following": following}

## Older saves know nothing about pieces. Every mission they did brought one.
func restore(state: Dictionary, missions_done: int) -> void:
	told.clear()
	for id: Variant in _list(state.get("told")):
		if id is String and id.length() <= 40 and told.size() < 200:
			told[id] = true
	deeds.clear()
	count = _whole(state.get("count"))
	for entry: Variant in _list(state.get("deeds")).slice(-KEPT):
		if not entry is Dictionary or not entry.get("id") in DEEDS:
			continue
		var deed := {"id": entry.id, "n": mini(_whole(entry.get("n")), count)}
		for key: String in NUMBERS:
			if entry.has(key):
				deed[key] = _whole(entry[key])
		for key: String in WORDS:
			if entry.get(key) is String:
				deed[key] = str(entry[key]).left(40)
		if deed.has("land") and not deed.land in LANDS:
			continue
		deeds.append(deed)
	heard.clear()
	if state.get("heard") is Dictionary:
		for who: Variant in state.heard:
			if who is String and who.length() <= 20 and heard.size() < 12:
				heard[who] = mini(_whole(state.heard[who]), count)
	last_memory = mini(_whole(state.get("last_memory")), count)
	following = mini(_whole(state.get("following")), 10)
	pieces.clear()
	for land: Variant in _list(state.get("pieces")).slice(-PIECES):
		if land in LANDS:
			pieces.append(land)
	while pieces.size() < mini(missions_done, PIECES):
		pieces.push_front(LANDS[(missions_done - pieces.size()) % LANDS.size()])

func _list(value: Variant) -> Array:
	return value if value is Array else []

func _whole(value: Variant) -> int:
	return clampi(int(value), 0, 9999999) if (value is int or value is float) and is_finite(float(value)) else 0
