class_name DeveloperMode
extends Node
## Full control over the game, for whoever is making it: scenes again, the
## time of day, abilities, the story from any point, fights and missions. While
## it is on nothing is saved, and turning it off puts everything back: the
## save, the runner, the light and the speed of the game.

signal changed(on: bool)
## The page has done its work, and the game goes on.
signal going_on
## Another save counts from now on. Everything has to be shown again.
signal retold

const NEAR := 2.7

var on: bool:
	get: return _progress.developer_unlock
var scenes := ScenePlayer.new()
## How fast the game runs, 1 being normal.
var speed := 1.0:
	set(value):
		speed = clampf(value, 0.05, 4.0)
		Engine.time_scale = speed
## Nothing moves, except the camera when it flies by itself.
var frozen := false
## The shadow of the Null, from 0 to 1, or -1 for what the game wants.
var gloom := -1.0
## The Hollow hurt nobody.
var harmless := false:
	set(value):
		harmless = value
		HollowField.tame = value
## Stamina, magic and the Astral Form never run out.
var endless := false:
	set(value):
		endless = value
		_runner.stamina.endless = value
		magic.endless = value
		astral.endless = value
## Playing with friends. Whatever they share is theirs as well.
var together := func() -> bool: return false

var guide: StoryGuide
var truth: TruthJourney
var opening: OpeningJourney
var beyond: BeyondJourney
var defense: IslandDefense
var missions: MissionRun
var war: CenterWar
var blade: BladeFighter
var magic: MagicCaster
var astral: AstralForm
var valley: WillowRun
var hud: GameHUD
var preferences: SunskipPreferences
## The step of the story that was chosen last, "" for the own save.
var playing_from := ""

var _runner: SunskipRunner
var _camera: FollowCamera
var _progress: ParkourProgress
var _journey: TutorialJourney
# What the runner was doing when the mode was turned on.
var _from := Vector3.ZERO
var _from_place := ""
var _heading := 0.0
var _was_opening := false
## The mission that goes on is not the one it was.
var _meddled := false
var _hour := 12.0

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, journey: TutorialJourney, parts: Dictionary) -> void:
	_runner = runner
	_camera = camera
	_progress = progress
	_journey = journey
	for part: String in parts:
		set(part, parts[part])
	scenes.name = "Scenes"
	scenes.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(scenes)
	scenes.setup({"runner": runner, "camera": camera, "hud": hud, "journey": journey, "progress": progress, "valley": valley,
		"beyond": beyond, "opening": opening, "truth": truth, "defense": defense, "astral": astral, "magic": magic, "blade": blade, "together": together})
	scenes.leaving.connect(_leave_everything.bind(true))

func _exit_tree() -> void:
	Engine.time_scale = 1.0

func turn(enabled: bool) -> void:
	if enabled == on:
		return
	if enabled:
		_from = _runner.footing()
		_from_place = _journey.place
		_heading = _runner.local_input.camera_yaw
		_was_opening = opening.active()
		_meddled = false
		_hour = valley.mood.hour
	else:
		scenes.stop()
		fly(false)
		_leave_everything()
	_progress.set_developer_mode(enabled)
	playing_from = ""
	if not enabled:
		_let_go()
		_go_back()
		retold.emit()
		if _was_opening:
			opening.begin()
	changed.emit(enabled)

## To where the runner was, or close to it when that place is gone by now.
func _go_back() -> void:
	if _from_place == NightLayout.ID or _from_place == Drift.ID and (_journey.place != Drift.ID or _meddled):
		var spot := IslandAtlas.spot("anchor" if _from_place == NightLayout.ID else IslandAtlas.HOME)
		_put(spot.arrival_point(), spot.heading, spot.island)
	else:
		_put(_from, _heading, _from_place)

## Every knob back to where the game has it.
func _let_go() -> void:
	speed = 1.0
	frozen = false
	gloom = -1.0
	harmless = false
	endless = false
	valley.mood.stopped = false
	valley.mood.hour = _hour
	valley.mood.choose(preferences.day_moves, preferences.hour)
	_camera.let_loose(false)
	_camera.alone = false
	hud.bare = false
	_progress.lent_level = 0
	war.first_wave = 1
	blade.take(_progress.weapon)

## Nothing goes on where the runner was: no scene, and no trip through a rift.
## Some places disappear behind a runner, and `for_good` leaves those as well.
func _leave_everything(for_good := false) -> void:
	opening.let_go()
	beyond.let_go()
	truth.let_go()
	war.leave()
	var halfway := _journey.travelling
	_journey.passage.stop()
	if missions.let_go() or halfway or for_good and _journey.place in ScenePlayer.FLEETING:
		var place := IslandAtlas.HOME if _journey.place in ScenePlayer.FLEETING else _journey.place
		var spot := IslandAtlas.nearest(place, _runner.global_position)
		_put(spot.arrival_point(), spot.heading, spot.island)

func fly(enabled: bool) -> void:
	if enabled != _runner.flying and (on or not enabled) and not _runner.carried:
		_runner.set_flying(enabled)

# --- Places ---

func go(spot: IslandAtlas.Spot) -> void:
	if not on:
		return
	_leave_everything()
	_put(spot.arrival_point(), spot.heading, spot.island)

## To somewhere close to this place, with the eyes on it.
func go_near(island: String, place: Vector3) -> void:
	if not on:
		return
	var spot := IslandAtlas.nearest(island, place)
	go(spot)
	var middle := Vector2(place.x, place.z)
	var side := spot.arrival - middle
	side = side.normalized() if side.length() > 0.5 else Vector2.DOWN
	for turn: float in [0.0, 0.7, -0.7, 1.4, -1.4, 2.2, -2.2, PI]:
		var at := middle + side.rotated(turn) * NEAR
		var foot := _floor_at(Vector3(at.x, place.y, at.y))
		if foot.is_finite() and absf(foot.y - place.y) < 4.5:
			_put(foot + Vector3.UP * 0.05, atan2(at.x - middle.x, at.y - middle.y), island)
			return

func _floor_at(at: Vector3) -> Vector3:
	var space := _runner.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.4, at + Vector3.DOWN * 6.0, _runner.collision_mask)
	ray.exclude = [_runner.get_rid()]
	var hit := space.intersect_ray(ray)
	return hit.position if not hit.is_empty() and Vector3(hit.normal).y > 0.75 else Vector3.INF

func _put(at: Vector3, heading: float, island := "") -> void:
	var flying := _runner.flying
	_runner.place_at(at, heading)
	_camera.face(Vector3.FORWARD.rotated(Vector3.UP, heading))
	_camera.settle(at)
	if island.is_empty():
		island = IslandAtlas.island_at(at)
	if not island.is_empty() and island != _journey.place:
		_journey.tracker.set_island(island)
		_journey.moved.emit(island)
	valley.mood.arrive(_journey.place, valley.mood.wanted)
	if flying:
		_runner.set_flying(true)

# --- The runner ---

## The mark, and with it how far the runner is on the road to the UPPER.
func set_phase(phase: int) -> void:
	if not on:
		return
	_progress.phase = clampi(phase, 1, AstralPath.PHASES.size())
	_runner.mark.grow(_progress.phase, maxf(_progress.essence(), (_progress.phase - 1) / 6.0), false)

func boost(id: String, factor: float) -> void:
	if on:
		_progress.boosts[id] = factor

# --- The story ---

## The story from the beginning of this step, on a save that is made for it.
func play_from(id: String) -> void:
	if not on:
		return
	_leave_everything()
	_progress.rehearse(StoryProfile.before(guide.line, id))
	playing_from = id
	guide.start_over()
	retold.emit()
	go(StoryProfile.spot(id))
	going_on.emit()
	if id == "home":
		opening.begin()

## The story where the runner really is, without changing the real one.
func play_own() -> void:
	if not on:
		return
	_leave_everything()
	_progress.rehearse(_progress.own_save())
	playing_from = "own"
	guide.start_over()
	retold.emit()
	going_on.emit()

## Everything stands still again.
func stop_story() -> void:
	if not _progress.rehearsing:
		return
	_leave_everything(true)
	_progress.end_rehearsal()
	playing_from = ""
	guide.start_over()
	retold.emit()

## What has to happen now, has happened.
func finish_step() -> void:
	var step := guide.step
	if not on or step == null:
		return
	_leave_everything(true)
	var save := _progress.present()
	StoryProfile.finish(save, step.id)
	_progress.rehearse(save)
	if playing_from.is_empty():
		playing_from = "own"
	guide.refresh()
	retold.emit()

## Right to where the next step happens.
func go_to_goal() -> void:
	var step := guide.step
	if not on or step == null:
		return
	if step.id == "home":
		play_from("home")
		return
	var place := guide.place_of(step)
	if step.id == "anchor":
		go(IslandAtlas.spot("anchor"))
	elif place.is_empty():
		go(StoryProfile.spot(step.id))
	else:
		go_near(place[0], place[1])
	going_on.emit()

# --- Fights ---

func start_attack() -> void:
	if not on:
		return
	_go_to_well()
	defense.remember(0, true)
	defense.wake()
	going_on.emit()

func next_wave() -> void:
	if not on:
		return
	_go_to_well()
	defense.hurry_on()
	going_on.emit()

func call_one(kind: HollowCreature.Kind) -> void:
	if not on:
		return
	_go_to_well()
	if kind == HollowCreature.Kind.HERALD:
		defense.call_wave(IslandDefense.WAVES.size() + 1)
	else:
		defense.call_one(kind)
	going_on.emit()

func end_attack(won: bool) -> void:
	if not on:
		return
	_go_to_well()
	defense.decide(won)
	going_on.emit()

func _go_to_well() -> void:
	_leave_everything()
	if not defense.on_island(_runner.global_position):
		go_near(IslandAtlas.WELL, ExpansionLayout.ground(ValleyGround.WELL + Vector2(2.6, 3.4), 1.0))

## A mission of this level, in this land and with this goal. "" and -1 stand
## for whatever comes.
func start_mission(level: int, land: String, goal: int) -> void:
	if not on:
		return
	_leave_everything()
	_meddled = true
	missions.prepare(level, MissionPlan.search(level, land, goal), MissionPlan.Kit.INITIATE)
	missions.begin()
	going_on.emit()

func go_to_anchor() -> void:
	if missions.inside and not _journey.travelling:
		var anchor := missions.world.anchor
		var at := anchor.threshold()
		var way := anchor.global_position - at
		_put(at + Vector3.UP * 0.05, atan2(-way.x, -way.z), Drift.ID)
	going_on.emit()

func clear_mission() -> void:
	_meddled = true
	missions.clear_the_way()
	going_on.emit()

func light_anchor() -> void:
	_meddled = true
	go_to_anchor()
	missions.light_now()

## The war for the crystal, from this wave on.
func start_war(wave: int) -> void:
	if not on:
		return
	_go_to_center()
	war.skip_to(wave)
	going_on.emit()

func finish_war_wave() -> void:
	if not on or not war.fighting():
		return
	war.finish_wave()
	going_on.emit()

## One of them, or a leader, in the wave that goes on.
func call_fighter(kind: HollowCreature.Kind) -> void:
	if not on:
		return
	_go_to_center()
	if not war.fighting():
		war.skip_to(1)
	war.call_one(kind)
	going_on.emit()

func give_boosts(count: int) -> void:
	if not on or not war.taking_part():
		return
	war.lend(count)
	going_on.emit()

func end_war() -> void:
	if not on:
		return
	war.give_up()
	going_on.emit()

func _go_to_center() -> void:
	if _journey.place != CenterLayout.ID or _journey.travelling:
		go(CenterLayout.spot())

# --- Keys ---

func _unhandled_input(event: InputEvent) -> void:
	if on and not get_tree().paused and _runner.local_input.enabled and event.is_action_pressed("free_flight") and not event.is_echo():
		fly(not _runner.flying)
		get_viewport().set_input_as_handled()
