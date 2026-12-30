class_name ScenePlayer
extends Node3D
## Plays every scene, effect and move of the game again, as often as somebody
## wants, for the Developer Tools. SceneActs says what there is to see. Nothing
## in it counts, and afterwards the runner is back where they were.

## Somebody wants to see something: whatever else goes on has to end first.
signal leaving
## The first scene begins, or the last one is over.
signal staged(on: bool)
## The programme came to its end, or somebody stopped it.
signal over

## Something to look at.
class Act:
	var id := ""
	var title := ""
	var group := ""
	## Puts everything in its place.
	var begin := Callable()
	## Gets the seconds since the beginning, every picture.
	var run := Callable()
	## Gives where the camera is, what it looks at and how wide, for a scene
	## that has no camera of its own.
	var shot := Callable()
	## Whether it is still going on. Without this it takes `seconds`.
	var busy := Callable()
	var end := Callable()
	var seconds := 6.0
	## So long the picture stays afterwards.
	var tail := 0.0
	## Words come in from above, where the upper bar would be in the way.
	var news := false

const DARK := Color(0.004, 0.005, 0.012, 1.0)
const KEYS := [["E", "Next"], ["R", "Again"], ["L", "Repeat"], ["K", "Freeze"], ["V", "Fly around"], ["H", "Only the picture"], ["ESC", "Stop"]]
## Places that disappear as soon as somebody leaves them.
const FLEETING := [Drift.ID, HomeLayout.ID, NightLayout.ID]

var acts: Array[Act] = []
## The one that plays now, or null.
var act: Act
var clock := 0.0
## Starts all over after the last one.
var looped := false:
	set(value):
		looped = value
		_explain()
## What was played before, to see it again.
var last: Array = []

var together := func() -> bool: return false
var runner: SunskipRunner
var camera: FollowCamera
var hud: GameHUD
var journey: TutorialJourney
var progress: ParkourProgress
var valley: WillowRun
var beyond: BeyondJourney
var opening: OpeningJourney
var truth: TruthJourney
var defense: IslandDefense
var astral: AstralForm
var magic: MagicCaster
var blade: BladeFighter
## Where the runner stands in this one, and which way they look.
var spot := Vector3.ZERO
var yaw := 0.0

var _ids: Array = []
var _number := 0
var _left := -1.0
var _home := {}
var _was_tame := false
var _props: Array[Node] = []
var _effects: Array[Node3D] = []
var _hidden: Array[Node3D] = []

func setup(game: Dictionary) -> void:
	for part: String in game:
		set(part, game[part])
	acts = SceneActs.list(self)

func find(id: String) -> Act:
	for one in acts:
		if one.id == id:
			return one
	return null

func groups() -> Array[String]:
	var found: Array[String] = []
	for one in acts:
		if not one.group in found:
			found.append(one.group)
	return found

func of(group: String) -> Array[Act]:
	return acts.filter(func(one: Act) -> bool: return one.group == group)

func playing() -> bool:
	return act != null

# --- The programme ---

## Shows one or more in a row, all over again when it is looped.
func play(ids: Array, loop := false) -> void:
	# Friends share the well, so nobody rehearses a fight there meanwhile.
	ids = ids.filter(func(id: String) -> bool: return find(id) != null and not (together.call() and id.begins_with("well_")))
	if ids.is_empty() or not progress.developer_unlock:
		return
	if not playing():
		_leave_home()
	_ids = ids
	last = ids.duplicate()
	_number = 0
	looped = loop
	_start()

func next() -> void:
	if not playing():
		return
	_number += 1
	if _number < _ids.size() or looped:
		_number %= _ids.size()
		_start()
	else:
		stop()

func again() -> void:
	if playing():
		_start()

func stop() -> void:
	if not playing():
		return
	_clean_up()
	act = null
	progress.still = false
	HollowField.tame = _was_tame
	_come_home()
	hud.set_scene(false)
	hud.leave_room(false)
	hud.explain_scene()
	staged.emit(false)
	over.emit()

func _start() -> void:
	_clean_up()
	act = find(_ids[_number])
	clock = 0.0
	_left = -1.0
	spot = _home.at
	yaw = _home.yaw
	act.begin.call()
	hud.leave_room(act.news)
	hud.set_scene(true)
	hud.flash(DARK)
	_explain()
	_film()

func _process(delta: float) -> void:
	if act == null:
		return
	clock += delta
	if act.run.is_valid():
		act.run.call(clock)
	if _left < 0.0:
		var done: bool = clock > 0.3 and not act.busy.call() if act.busy.is_valid() else clock >= act.seconds
		if done:
			_left = act.tail
			# The scene itself has put the bars away already.
			hud.set_scene(true)
	else:
		_left = maxf(0.0, _left - delta)
	_film()
	if _left == 0.0:
		next()

func _film() -> void:
	if act == null or not act.shot.is_valid():
		return
	var picture: Array = act.shot.call(clock)
	camera.compose(picture[0], picture[1], picture[2])
	camera.shot_share = 1.0

func _explain() -> void:
	if act == null:
		return
	var words := act.title
	if _ids.size() > 1:
		words += "   ·   %d of %d" % [_number + 1, _ids.size()]
	if looped:
		words += "   ·   Repeats"
	hud.explain_scene(words, KEYS)

# --- Before and after ---

func _leave_home() -> void:
	leaving.emit()
	var at := runner.global_position if runner.flying or runner.is_on_floor() else runner.footing()
	_home = {"island": journey.place, "at": at, "yaw": camera.yaw, "flying": runner.flying}
	_was_tame = HollowField.tame
	HollowField.tame = true
	progress.still = true
	if runner.flying:
		runner.set_flying(false)
	staged.emit(true)

func _come_home() -> void:
	stand(_home.island, _home.at, _home.yaw)
	runner.automatic_simulation = true
	if _home.flying:
		runner.set_flying(true)

## Whatever the last one left behind goes back to how the game wants it.
func _clean_up() -> void:
	if act != null and act.end.is_valid():
		act.end.call()
	opening.let_go()
	beyond.let_go()
	truth.let_go()
	journey.passage.stop()
	valley.homecoming.let_go()
	if defense.showing:
		defense.remember(progress.defended, progress.phase >= 2)
	astral.leave()
	for effect in _effects:
		ArcaneShow.give_back(effect)
	for prop in _props:
		if is_instance_valid(prop):
			prop.queue_free()
	for person in _hidden:
		person.visible = true
	_hidden.clear()
	_effects.clear()
	_props.clear()
	runner.posing = Callable()
	runner.automatic_simulation = true
	runner.visual.clear_reaction()
	runner.mark.grow(progress.phase, progress.essence(), false)
	hud.clear_news()
	camera.shot_share = 0.0

# --- For the acts ---

## Puts the runner somewhere at once, on any island.
func stand(island: String, at: Vector3, heading: float) -> void:
	if journey.place != island:
		journey.tracker.set_island(island)
		valley.mood.arrive(island, defense.gloom() if island == IslandAtlas.WELL else 0.0)
	runner.place_at(at, heading)
	camera.face(Vector3.FORWARD.rotated(Vector3.UP, heading))
	camera.settle(at)
	spot = at
	yaw = heading

func stand_at(place: IslandAtlas.Spot) -> void:
	stand(place.island, place.arrival_point(), place.heading)

## The runner does not move by themselves until this one is over.
func hold() -> void:
	runner.automatic_simulation = false

## Back to where everything began, for something that can be seen anywhere.
func stay_here() -> void:
	stand(_home.island, _home.at, _home.yaw)
	hold()
	# The village walks on, but not through the picture.
	for person: Node3D in valley.residents + valley.life.folk:
		if person.visible:
			person.visible = false
			_hidden.append(person)

## A place as the runner sees it: to the right, up and behind them.
func beside(offset: Vector3) -> Vector3:
	return spot + offset.rotated(Vector3.UP, yaw)

## The same as a picture. Walls and hills do not come in between.
func seen(from: Vector3, look: Vector3, fov: float) -> Array:
	return clear_view(beside(from), beside(look), fov)

func clear_view(at: Vector3, middle: Vector3, fov: float) -> Array:
	var ray := PhysicsRayQueryParameters3D.create(middle, at, 1)
	ray.exclude = [runner.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty():
		at = middle.lerp(hit.position, 0.92)
	return [at, middle, fov]

func add_prop(prop: Node) -> void:
	_props.append(prop)
	add_child(prop)

## A light of the library that stays until the end of this one.
func lend(look: String, at: Vector3, size := 1.0, way := Vector3.RIGHT, colors := "") -> Node3D:
	var frame := Node3D.new()
	add_prop(frame)
	frame.global_transform = Transform3D(ArcaneShow.basis_along(way).scaled(Vector3.ONE * size), at)
	var effect := ArcaneShow.borrow(look, frame, colors)
	if effect != null:
		_effects.append(effect)
	return frame
