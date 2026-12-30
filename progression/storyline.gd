class_name Storyline
extends RefCounted
## The thread that runs through the game: the chapters of the world bible, and
## in each of them the next thing to do. Nothing is written down about a step.
## What the save already knows says how far the story is, so whoever did
## something early simply skips it. StoryGuide knows where every step happens.

class Step:
	var id := ""
	## What to do, and how or where.
	var words := ""
	var tip := ""
	## A place for StoryGuide, or "" when there is nothing to walk to.
	var place := ""
	var done: Callable
	## Gives how many there are and how many it takes. Not every step counts.
	var count: Callable

	func is_done() -> bool:
		return done.call()

	func amount() -> Vector2i:
		return count.call() if count.is_valid() else Vector2i.ZERO

class Chapter:
	var number := 1
	var title := ""
	## What it is about, for the Field guide.
	var line := ""
	var steps: Array[Step] = []
	## Chapters that have to be over before this one begins.
	var after: Array[int] = []
	## It goes on by itself, next to the others.
	var alongside := false
	## Still to be written.
	var later := false

	func is_done() -> bool:
		return not later and steps.all(func(step: Step) -> bool: return step.is_done())

	func next() -> Step:
		for step in steps:
			if not step.is_done():
				return step
		return null

	func numeral() -> String:
		return ["I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][clampi(number, 1, 10) - 1]

var chapters: Array[Chapter] = []
## Answers what chapter VI knows about itself. TruthJourney sets it.
var truth := func(id: String) -> bool: return _story.has(id)
## How many of the four places have shown what they remember.
var shards := func() -> int: return 0
## A chapter that somebody only wants to try out, whatever the save says, or 0.
var trying := 0
var _progress: ParkourProgress
var _story: Chronicle
var _last: Chapter

func _init(progress: ParkourProgress) -> void:
	_progress = progress
	_story = progress.chronicle
	_write()

func chapter(number: int) -> Chapter:
	return chapters[clampi(number, 1, chapters.size()) - 1]

func is_open(which: Chapter) -> bool:
	return which.number == trying or not which.later and which.after.all(func(number: int) -> bool: return chapter(number).is_done())

## The chapter that leads now: the one somebody chose to follow, or else the
## first that is not over. What goes on by itself comes last.
func current() -> Chapter:
	if trying > 0:
		return chapter(trying)
	var chosen := _story.following
	if chosen > 0 and chosen <= chapters.size() and is_open(chapter(chosen)) and not chapter(chosen).is_done():
		return chapter(chosen)
	for beside: bool in [false, true]:
		for which in chapters:
			if which.alongside == beside and is_open(which) and not which.is_done():
				return which
	return chapters[-1]

func follow(which: Chapter) -> void:
	_story.follow(which.number)

func done_count() -> int:
	return chapters.filter(func(which: Chapter) -> bool: return which.is_done()).size()

# --- The chapters ---

func _write() -> void:
	var magic := _progress.magic
	_begin(1, "The Awakening", "An evening in your own room, a crack in time, and a stranger with the same blue mark.")
	_step("home", "Live through the evening it began", "Play alone, on the title screen", "",
		func() -> bool: return not _progress.is_fresh())
	_step("meet", "Talk to Tharser", "He stands beside the blue rift", "guide",
		func() -> bool: return _progress.met_guide or _progress.tutorial_done())

	_begin(2, "Beyond the Rift", "A broken world above the clouds, a school for your feet, and an old man in the rain.", [1])
	_step("dawn", "Step through the rift to Dawn Isle", "Tharser holds it open for you", "guide",
		func() -> bool: return _progress.visited.has(IslandAtlas.SCHOOL) or not _progress.lessons.is_empty())
	_step("lessons", "Learn the five lessons", "Trail School, on Dawn Isle", "lesson", _progress.tutorial_done,
		func() -> Vector2i: return Vector2i(_progress.lessons.size(), ParkourProgress.LESSON_COUNT))
	_step("sent", "Tell Tharser that you are ready", "Beside the blue rift", "guide",
		func() -> bool: return _story.has("sent") or magic.rift_open or magic.awakened)
	_step("violet", "Step into the violet rift", "It opens beside Owen's stall in Willow Run", "violet",
		func() -> bool: return magic.arrived or magic.awakened)
	_step("wizard", "Talk to the old man in the rain", "Across the water, in The Beyond", "wizard",
		func() -> bool: return magic.explained or magic.awakened and _progress.missions_done > 0)
	_step("pieces", "Show Tharser what woke up in you", "Beside the blue rift", "guide",
		func() -> bool: return _story.has("pieces"))

	_begin(3, "Echoes of a Broken World", "The pieces of this world still drift somewhere. And one man in the village remembers how it broke.", [2])
	_step("mission", "Bring one piece of the world home", "Ask Tharser for a mission", "guide",
		func() -> bool: return _progress.missions_done > 0)
	_step("owen", "Listen to what Owen remembers", "He keeps the stall on the plaza", "owen", _heard_owen)
	_step("anchor", "Follow the path without a sign", "North of the tarn, through a broken arch", "north",
		func() -> bool: return _progress.story.has("anchor"))
	_step("gate", "Tell Tharser about the empty gate", "Beside the blue rift", "guide",
		func() -> bool: return _progress.story.has("tharser_gate"))

	_begin(4, "The Hollow Arrival", "In the east something drinks the color out of an island. It is the island you can still save.", [3])
	_step("wake", "Gather three golden suns", "Their light wakes your mark", "sun",
		func() -> bool: return _progress.phase >= 2,
		func() -> Vector2i: return Vector2i(mini(3, _progress.collected.size()), 3))
	_step("well", "Save Wellspring from the Hollow", "Tharser can bring you there", "well",
		func() -> bool: return _progress.defended > 0)
	_step("hunt", "Ask Tharser why they came here", "Beside the blue rift", "guide",
		func() -> bool: return _progress.story.has("hollow_hunt"))

	_begin(5, "Astral Ascension", "Every fight makes your magic grow, until your body becomes too small for it. This one goes on by itself, next to the others.", [2])
	_last.alongside = true
	_step("grow", "Let your magic grow", "Magic that hits the Hollow makes it stronger", "",
		func() -> bool: return magic.owns(AstralForm.ID),
		func() -> Vector2i: return Vector2i(magic.level, magic.rules.find(AstralForm.ID).mastery_level))
	_step("form", "Leave your body behind", "Press 2, and fly where you look", "",
		func() -> bool: return _story.has("flew") or _progress.hints.has("astral"))

	_begin(6, "Fractured Truths", "What Owen saw that night does not fit what the UPPER wrote down.", [3, 4])
	_step("lantern", "Look for Owen", "His stall is empty. He went north, with a lantern", "arch",
		func() -> bool: return truth.call("vi_lantern"))
	_step("shards", "Find out what the stones remember", "Owen's lantern burns brighter when you come close", "shard",
		func() -> bool: return shards.call() >= 4,
		func() -> Vector2i: return Vector2i(shards.call(), 4))
	_step("gate_vi", "Meet Owen at the empty gate", "Past the broken arch, across the old stones", "gate",
		func() -> bool: return truth.call("vi_seen"))
	_step("owen_vi", "Tell Owen what you saw", "He waits beside the gate", "gate_owen",
		func() -> bool: return truth.call("vi_owen"))
	_step("tharser_vi", "Ask Tharser how many came home", "Beside the blue rift", "guide",
		func() -> bool: return truth.call("vi_tharser"))
	_step("choice", "Decide who may know", "Owen waits for you on the plaza", "plaza",
		func() -> bool: return truth.call("vi_told") or truth.call("vi_kept"))

	_begin(7, "The Forsaken God", "To be continued.", [6])
	_last.later = true

func _begin(number: int, title: String, line: String, after: Array[int] = []) -> void:
	_last = Chapter.new()
	_last.number = number
	_last.title = title
	_last.line = line
	_last.after = after
	chapters.append(_last)

func _step(id: String, words: String, tip: String, place: String, done: Callable, count := Callable()) -> void:
	var step := Step.new()
	step.id = id
	step.words = words
	step.tip = tip
	step.place = place
	step.done = done
	step.count = count
	_last.steps.append(step)

func _heard_owen() -> bool:
	return VillageTalk.MEMORIES.keys().any(func(id: String) -> bool: return _progress.story.has(id))
