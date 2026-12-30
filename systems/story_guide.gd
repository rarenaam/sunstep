class_name StoryGuide
extends Node
## Knows where the next step of the story happens and leads the way there. What
## the steps are is written in Storyline, how it looks in StoryCard.

## The story went on while somebody was playing.
signal moved_on
signal chapter_began(chapter: Storyline.Chapter)

## Seconds between two looks.
const LOOK := 0.35
## Islands between which nobody needs a rift.
const ON_FOOT := [["willow", "forest", "ridge", "anchor"], ["dawn", "gale"]]
## Where each lesson is learned, in Trail School coordinates.
const LESSON_PLACES := {"steps": Vector2(-10.2, -4.7), "vault": Vector2(-7.1, -8.6), "slide": Vector2(-2.8, -14.4),
	"crouch": Vector2(-2.8, -24.6), "gap": Vector2(-19.1, -22.0)}
const RIFT_WORDS := "Tharser's rift brings you there"
const VIOLET_WORDS := "Back through the violet rift"

var line: Storyline
var chapter: Storyline.Chapter
var step: Storyline.Step
## Where the next step happens, or the door that leads there. Infinity when
## there is nowhere to go.
var goal := Vector3.INF
## Said instead of the usual tip when the way leads through a door first.
var way := ""
## What to do right now, and how.
var words := ""
var tip := ""
## Places that only chapter VI knows. TruthJourney answers for them.
var truth_place := func(_place: String) -> Array: return []
## Something that comes before the next step: words, a tip and where, or
## nothing. This one also belongs to chapter VI.
var aside := func() -> Array: return []
## Something that has to be told before a new chapter can begin.
var held_up := func() -> bool: return false

var _runner: SunskipRunner
var _progress: ParkourProgress
var _journey: TutorialJourney
var _valley: WillowRun
var _beyond: BeyondJourney
var _hud: GameHUD
var _wait := 0.0
var _known := false
var _news: Storyline.Chapter

func setup(runner: SunskipRunner, progress: ParkourProgress, journey: TutorialJourney, valley: WillowRun, beyond: BeyondJourney, hud: GameHUD) -> void:
	_runner = runner
	_progress = progress
	_journey = journey
	_valley = valley
	_beyond = beyond
	_hud = hud
	line = Storyline.new(progress)

## Looks again at once, for whoever just changed something.
func refresh() -> void:
	_wait = 0.0
	_look()

## Another save counts from now on. Its chapter introduces itself, unless it
## has done that before.
func start_over() -> void:
	chapter = null
	step = null
	_news = null
	refresh()

## The island and the place where a step happens, or nothing.
func place_of(which: Storyline.Step) -> Array:
	return [] if which.place.is_empty() else _where(which.place)

func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = LOOK
	_look()
	_announce()

func _look() -> void:
	var before := step
	var from := chapter
	chapter = line.current()
	step = chapter.next()
	_find_goal()
	words = step.words if step != null else chapter.title
	tip = chapter.line if step == null else (step.tip if way.is_empty() else way)
	var first: Array = aside.call()
	if not first.is_empty():
		words = first[0]
		tip = first[1]
		goal = first[2]
	if not _known:
		# A save that was already on its way needs no introductions.
		_known = true
		for which in line.chapters:
			if which.number <= chapter.number:
				_progress.chronicle.tell("chapter_%d" % which.number)
		return
	if chapter != from:
		if _progress.chronicle.tell("chapter_%d" % chapter.number) and not _progress.frozen:
			_news = chapter
	if step != before:
		moved_on.emit()

## A new chapter waits for a quiet moment.
func _announce() -> void:
	if _news == null or not _hud.page.is_empty() or _hud.announcing() or _hud.greeting() or held_up.call() or _journey.travelling or _journey.place in [Drift.ID, HomeLayout.ID, NightLayout.ID]:
		return
	chapter_began.emit(_news)
	_news = null

func _find_goal() -> void:
	goal = Vector3.INF
	way = ""
	if step == null or step.place.is_empty():
		return
	var found := _where(step.place)
	if found.is_empty():
		return
	var island: String = found[0]
	var here := _journey.place
	if _together(here, island):
		goal = found[1]
	elif here == BeyondLayout.ID:
		goal = _beyond.inner.global_position + Vector3.UP * 1.4
		way = VIOLET_WORDS
	elif island == BeyondLayout.ID and _together(here, IslandAtlas.HOME):
		goal = _violet_door()
	elif not IslandAtlas.has_own_door(here):
		goal = _head(_journey.guide)
		way = RIFT_WORDS

func _together(one: String, other: String) -> bool:
	return one == other or ON_FOOT.any(func(land: Array) -> bool: return one in land and other in land)

## The island and the exact place, or nothing.
func _where(place: String) -> Array:
	match place:
		"guide":
			return [] if IslandAtlas.has_own_door(_journey.place) and _journey.place != BeyondLayout.ID else [_journey.post.island, _head(_journey.guide)]
		"lesson":
			return [IslandAtlas.SCHOOL, ExpansionLayout.school(LESSON_PLACES.get(_journey.next_lesson(), Vector2(-10.2, -4.7)), 2.4)]
		"violet":
			return [IslandAtlas.HOME, _violet_door()]
		"wizard":
			return [BeyondLayout.ID, _valley.beyond.wizard.global_position + Vector3.UP * 2.6]
		"owen":
			return [IslandAtlas.HOME, _head(_valley.resident("Owen"))]
		"north":
			return _north(ExpansionLayout.ground(ExpansionLayout.OLD_ANCHOR, 3.0))
		"sun":
			return _nearest_sun()
		"well":
			return [IslandAtlas.WELL, ExpansionLayout.ground(ValleyGround.WELL, 3.6)]
	var found: Array = truth_place.call(place)
	return _north(found[1]) if not found.is_empty() and found[0] == "anchor" else found

## First to the arch, and from there across the old stones.
func _north(there: Vector3) -> Array:
	var at := _runner.global_position
	var arch := ExpansionLayout.OLD_ARCH
	if _journey.place != "anchor" and (at.z > arch.y + 1.0 or at.y < ValleyGround.HIGHLAND - 3.0):
		return ["willow", ExpansionLayout.ground(arch, 2.6)]
	return ["anchor", there]

func _head(who: Node3D) -> Vector3:
	return who.global_position + Vector3.UP * 2.5

func _violet_door() -> Vector3:
	return ExpansionLayout.ground(BeyondLayout.DOOR, 2.4)

func _nearest_sun() -> Array:
	var best := []
	var least := INF
	for token: Node3D in get_tree().get_nodes_in_group(&"suns"):
		var island := IslandAtlas.island_at(token.global_position)
		if token.is_queued_for_deletion() or not _together(_journey.place, island):
			continue
		var away := token.global_position.distance_to(_runner.global_position)
		if away < least:
			least = away
			best = [island, token.global_position + Vector3.UP * 0.9]
	return best
