class_name OpeningJourney
extends Node3D
## How it all began: an evening in your own room, a crack in time, and Tharser
## who comes to fetch you. The words and the pictures follow the first animatic of the game.

## A scene starts or ends. Meanwhile the runner does not listen to the keys.
signal staged(on: bool)
## A page is about to open, without stopping the world.
signal speaking
## The runner is on the islands now, one way or the other.
signal finished

const GUIDE := preload("res://scenes/warden.tscn")
const PLACE := HomeLayout.ID
const BEFORE := [
	"From the moment you were born, something about you was different.",
	"A small blue mark appeared on the back of your neck.",
	"Doctors ran every test. They found nothing unusual.",
	"As a child, you learned far faster than anyone expected.",
	"Your agility became extraordinary.",
	"Your strength grew beyond your age. And so did the mark.",
	"You hid it, hoping to live an ordinary life."
]
## What there is to see in the room, and what goes through your head.
const LOOKS := {
	"mirror": ["You pull your collar down and turn around. There it is, small and blue, in the middle of your neck.\n\nIt was smaller last year.", "Pull the collar up"],
	"letters": ["Letters from the hospital. Nine doctors, and nine times the same last line: we found nothing unusual.\n\nAfter that you stopped going.", "Put them back"],
	"medals": ["Four medals and a cup. After the last race somebody asked how hard you train.\n\nYou said: very hard. You do not train at all.", "Leave them there"],
	"window": ["Rain, all evening. Down in the street somebody runs for the last bus.\n\nYou could catch it from up here. You try not to think about things like that.", "Step back"]
}
const ENOUGH := 3
const RIFT_SECONDS := 16.0
const ARRIVE_SECONDS := 8.6

@export var patience := 80.0

## "" while it is not going on, else "born", "room", "rift", "talk", "leave" or "arrive".
var scene := ""
var clock := 0.0
var looked := {}
var guide: TrailNPC

var _runner: SunskipRunner
var _camera: FollowCamera
var _hud: GameHUD
var _journey: TutorialJourney
var _progress: ParkourProgress
var _valley: WillowRun
var _room: HomeRoom
var _wait := -1.0
var _step := 0
var _talking := false
## He has said what he came for.
var _offered := false
## Somebody only wants to see a part of it again. Nothing is told or saved.
var showing := false

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, hud: GameHUD, journey: TutorialJourney, valley: WillowRun) -> void:
	_runner = runner
	_camera = camera
	_progress = progress
	_hud = hud
	_journey = journey
	_valley = valley
	_room = valley.room
	hud.narrator.over.connect(func() -> void:
		if scene == "born":
			_enter_room())
	journey.passage.finished.connect(func() -> void:
		if scene == "leave" and _journey.place != PLACE:
			_begin("arrive"))

func active() -> bool:
	return not scene.is_empty()

func staging() -> bool:
	return scene in ["born", "rift", "leave", "arrive"]

## Nothing has happened yet, so this is where the story starts.
func wanted() -> bool:
	return _progress.is_fresh()

func begin() -> void:
	if active():
		return
	looked.clear()
	_hud.narrator.tell(BEFORE)
	_room.reset()
	_journey.tracker.set_island(PLACE)
	_valley.mood.arrive(PLACE, 0.0)
	_runner.place_at(HomeLayout.at(HomeLayout.START, 0.03), 0.0)
	_camera.face(Vector3(0.18, 0.0, -1.0).normalized())
	_camera.settle(_runner.global_position)
	for target: InteractionTarget in _room.targets.values():
		target.enabled = true
	_place_guide()
	_begin("born")

## Plays one of its parts once more: "born", "rift" or "leave", which goes on
## until the islands are in sight.
func show_again(which: String) -> void:
	let_go()
	showing = true
	_room.reset()
	_journey.tracker.set_island(PLACE)
	_valley.mood.arrive(PLACE, 0.0)
	_place_guide()
	for target: InteractionTarget in _room.targets.values():
		target.enabled = false
	match which:
		"born":
			_runner.place_at(HomeLayout.at(HomeLayout.START, 0.03), 0.0)
			_camera.face(Vector3(0.18, 0.0, -1.0).normalized())
			_camera.settle(_runner.global_position)
			_hud.narrator.tell(BEFORE)
			_begin("born")
		"rift":
			_crack()
		"leave":
			_runner.place_at(HomeLayout.at(HomeLayout.WITNESS, 0.03), _yaw(HomeLayout.WITNESS, HomeLayout.RIFT))
			_room.stop_time()
			_room.open_rift(0.0)
			guide.position = HomeLayout.at(HomeLayout.STRANGER, 0.02)
			guide.rotation.y = _yaw(HomeLayout.STRANGER, HomeLayout.WITNESS)
			guide.fade(true, 0.0)
			_go_with_him()

## Ends whatever goes on here on the spot, because the runner is about to be
## elsewhere. Nothing of it counts.
func let_go() -> void:
	if active():
		showing = true
		_hud.narrator.open(true)
		_hud.narrator.hush()
		_hud.title_card("", "")
		_finish(false)
	showing = false

func _place_guide() -> void:
	if guide == null:
		guide = GUIDE.instantiate() as TrailNPC
		guide.name = "Stranger"
		guide.watcher = _runner
		add_child(guide)
	guide.position = HomeLayout.at(HomeLayout.RIFT, 0.02)
	guide.fade(false, 0.0)
	guide.target.enabled = false
	guide.badge.hide()
	guide.set_process(false)
	guide.get_node("Body").process_mode = Node.PROCESS_MODE_DISABLED

func _begin(name: String) -> void:
	scene = name
	clock = 0.0
	_step = 0
	_hud.set_scene(true)
	staged.emit(true)

func _end_scene(next: String) -> void:
	scene = next
	clock = 0.0
	_step = 0
	_hud.set_scene(false)
	staged.emit(false)

func _enter_room() -> void:
	if showing:
		_finish(false)
		return
	_end_scene("room")
	_wait = -1.0

## On to the next part. What a scene had to do is still done.
func skip() -> void:
	match scene:
		"born":
			_hud.narrator.skip()
		"rift":
			while _step < _cues().size():
				_play_cue()
			_meet()
		"arrive":
			_hud.title_card("", "")
			_finish()

## Straight to the islands, for whoever does not want a story now.
func leave_out() -> void:
	if not active() or _journey.travelling:
		return
	_hud.narrator.open(true)
	_hud.narrator.hush()
	_hud.flash(Color(0.006, 0.008, 0.018, 1.0))
	var spot := IslandAtlas.spot(IslandAtlas.HOME)
	_runner.place_at(spot.arrival_point(), spot.heading)
	_camera.face(spot.facing())
	_camera.settle(_runner.global_position)
	_journey.tracker.set_island(IslandAtlas.HOME)
	_valley.mood.arrive(IslandAtlas.HOME, 0.0)
	_finish(false)

func _finish(heard_it := true) -> void:
	_camera.shot_share = 0.0
	_talking = false
	_end_scene("")
	if guide != null:
		guide.queue_free()
		guide = null
	_room.reset()
	if showing:
		showing = false
		return
	_progress.chronicle.tell("home")
	if heard_it:
		_progress.chronicle.tell("chosen")
	_progress.save_now()
	finished.emit()

## Marks answer each other. From 0 to 1.
func resonance() -> float:
	return smoothstep(7.0, 11.0, clock) if scene == "rift" else (1.0 if scene in ["talk", "leave"] else 0.0)

# --- In the room ---

## Whether this belongs to the opening. Then it has been dealt with.
func open(target: InteractionTarget) -> bool:
	if scene == "talk" and guide != null and target == guide.target:
		_say(_last_question())
		return true
	if not target.has_meta(&"room"):
		return false
	if scene != "room":
		return true
	var id := str(target.get_meta(&"room"))
	speaking.emit()
	_hud.play_page()
	if id == "bed":
		_hud.show_dialogue(target, "An ordinary day tomorrow, if you are lucky.\n\nYou reach for the lamp.",
			[["Turn off the lamp", _to_bed], ["Not yet", _hud.close_dialogue]])
		return true
	looked[id] = true
	_hud.show_dialogue(target, LOOKS[id][0], [[LOOKS[id][1], _hud.close_dialogue]])
	return true

func _to_bed() -> void:
	_hud.close_dialogue()
	_wait = 0.5

func _process(delta: float) -> void:
	if not active():
		return
	clock += delta
	match scene:
		"room":
			_watch_the_evening(delta)
		"rift":
			var cues := _cues()
			while _step < cues.size() and clock >= cues[_step][0]:
				_play_cue()
			_walk_in(delta)
			_film_rift(clock)
			if clock >= RIFT_SECONDS:
				_meet()
		"talk":
			_follow_talk(delta)
		"leave":
			_walk_out(delta)
		"arrive":
			_film_arrival(clock)

func _watch_the_evening(delta: float) -> void:
	if not _hud.page.is_empty():
		return
	if _wait < 0.0:
		if looked.size() >= ENOUGH:
			_wait = 1.4
		elif clock > patience:
			_wait = 0.0
		return
	_wait -= delta
	if _wait <= 0.0 and _runner.is_on_floor():
		_wait = -1.0
		_crack()

# --- The crack ---

func _crack() -> void:
	for target: InteractionTarget in _room.targets.values():
		target.enabled = false
	_runner.place_at(HomeLayout.at(HomeLayout.WITNESS, 0.03), _yaw(HomeLayout.WITNESS, HomeLayout.RIFT))
	_begin("rift")

func _yaw(from: Vector2, to: Vector2) -> float:
	var way := to - from
	return atan2(-way.x, -way.y)

func _cues() -> Array:
	return [
		[0.2, func() -> void: _hud.narrator.say("Then, one evening, everything changed.", 3.0)],
		[1.7, _room.stop_time],
		[5.9, func() -> void:
			_room.open_rift(1.1)
			_hud.play_sound(RiftPassage.OPEN_SOUND)
			_hud.narrator.say("Time itself fractured. A stranger stepped through.", 3.5)],
		[7.7, guide.fade.bind(true, 0.5)],
		[9.9, func() -> void: _hud.narrator.say("You wanted to scream, but something stopped you.", 2.9)],
		[12.9, func() -> void: _hud.narrator.say("His mark was just like yours — only far more developed.", 3.1)]
	]

func _play_cue() -> void:
	(_cues()[_step][1] as Callable).call()
	_step += 1

## One slow step after another, out of the light.
func _walk_in(delta: float) -> void:
	var share := smoothstep(7.8, 9.8, clock)
	var before := guide.position
	guide.position = HomeLayout.at(HomeLayout.RIFT.lerp(HomeLayout.STRANGER, share), 0.02)
	guide.rotation.y = _yaw(HomeLayout.RIFT, HomeLayout.WITNESS)
	_pose(before.distance_to(guide.position) / maxf(delta, 0.001), delta)

func _pose(speed: float, delta: float) -> void:
	guide.model.animate(RunnerAnimator.Clip.WALK if speed > 0.15 else RunnerAnimator.Clip.IDLE, speed, 0.0, 0.0, delta)

func _shot(at: Vector3, look: Vector3, fov: float) -> void:
	_camera.compose(HomeLayout.at(Vector2(at.x, at.z), at.y), HomeLayout.at(Vector2(look.x, look.z), look.y), fov)
	_camera.shot_share = 1.0

func _film_rift(t: float) -> void:
	var dial := HomeRoom.CLOCK
	var he := HomeLayout.STRANGER
	var you := HomeLayout.WITNESS
	if t < 3.5:
		var near := smoothstep(0.0, 3.5, t)
		_shot(dial + Vector3(-0.35 + 0.12 * near, -0.22, 1.45 - 0.35 * near), dial, 40.0)
	elif t < 5.4:
		var slide := (t - 3.5) * 0.10
		_shot(Vector3(-0.25 - slide, 1.72, -2.1), Vector3(-1.0 - slide * 0.4, 1.75, -3.6), 46.0)
	elif t < 9.8:
		var near := smoothstep(5.4, 9.8, t)
		_shot(Vector3(-3.05 + 0.35 * near, 1.62, 2.35 - 0.25 * near), Vector3(1.25, 1.52, -0.45), 52.0)
	elif t < 12.8:
		var near := (t - 9.8) * 0.06
		_shot(Vector3(0.05 - near, 1.62, 0.36), Vector3(you.x, 1.56, you.y), 37.0)
	else:
		# From behind him: his neck, and small in front of him, you.
		var rise := smoothstep(12.8, 16.0, t)
		_shot(Vector3(he.x + 0.98, 2.50 + 0.10 * rise, he.y - 0.95), Vector3(he.x - 0.12, 2.12, he.y + 0.02), 40.0)

# --- The offer ---

func _meet() -> void:
	if showing:
		_hud.narrator.hush()
		_finish(false)
		return
	guide.position = HomeLayout.at(HomeLayout.STRANGER, 0.02)
	guide.set_rest(_yaw(HomeLayout.STRANGER, HomeLayout.WITNESS))
	guide.rotation.y = _yaw(HomeLayout.STRANGER, HomeLayout.WITNESS)
	guide.fade(true, 0.0)
	guide.set_process(true)
	guide.target.enabled = true
	guide.get_node("Body").process_mode = Node.PROCESS_MODE_INHERIT
	_hud.narrator.hush()
	_camera.face(HomeLayout.at(HomeLayout.STRANGER) - HomeLayout.at(HomeLayout.WITNESS))
	_end_scene("talk")
	_offered = false
	_say(["Do not be afraid. You and I are the same.", [["Who are you?", _tell_name], ["What happened to the clock?", _tell_clock]]])

func _tell_name() -> void:
	_say(["My name is Tharser. Look at my neck, and then think of your own.\n\nBefore birth, you were chosen by the UPPER, an ancient council of gods. They awakened a rare mutation in you. We defend worlds threatened by monsters.",
		[["What do you want from me?", _tell_offer], ["I must be dreaming", _tell_dream]]])

func _tell_clock() -> void:
	_say(["It has not stopped. It is between two ticks, and so is the rain, and so is everybody you know.\n\nNothing can reach them there.",
		[["Who are you?", _tell_name]]])

func _tell_dream() -> void:
	_say(["Then finish the dream first. I can wait. Time is the one thing we have enough of tonight.",
		[["What do you want from me?", _tell_offer]]])

func _tell_offer() -> void:
	_offered = true
	_say(["A distant planet is under attack. I have come to offer you a choice.\n\nTime here is frozen. Train, grow stronger, and return to this exact moment.\n\nWill you come with me?",
		[["I'm in.", _leave], ["What if I say no?", _tell_no], ["Give me a moment", _hud.close_dialogue]]])

func _tell_no() -> void:
	_say(["Then I step back, the clock goes on, and you have your evening. Nobody will ever blame you for it.\n\nBut you have wondered all your life what that mark is for. So did I, once.",
		[["I'm in.", _leave], ["Give me a moment", _hud.close_dialogue]]])

func _last_question() -> Array:
	return ["The clock has all the time in the world. So do we.\n\nWill you come with me?" if _offered else "Do not be afraid. You and I are the same.",
		[["I'm in.", _leave], ["What if I say no?", _tell_no], ["Not yet", _hud.close_dialogue]] if _offered else [["Who are you?", _tell_name], ["What happened to the clock?", _tell_clock]]]

func _say(page: Array) -> void:
	speaking.emit()
	_talking = true
	_hud.play_voice(GameHUD.REPLY if _hud.page == "dialogue" else GameHUD.GREET)
	_hud.show_dialogue(guide.target, page[0], page[1])

## The camera looks over your shoulder while the two of you talk.
func _follow_talk(delta: float) -> void:
	_talking = _talking and _hud.page == "dialogue"
	if _talking:
		var way := (_runner.global_position - guide.global_position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.2 else Vector3.BACK
		_camera.compose(_runner.global_position + way * 1.45 + Vector3.UP.cross(way) * 0.95 + Vector3.UP * 1.66, guide.global_position + Vector3.UP * 1.38, 48.0)
	_camera.shot_share = 1.0 if _talking and clock < 0.2 else move_toward(_camera.shot_share, 1.0 if _talking else 0.0, delta * 1.3)

# --- And away ---

func _leave() -> void:
	_talking = false
	_hud.close_dialogue()
	_go_with_him()

func _go_with_him() -> void:
	guide.set_process(false)
	guide.target.enabled = false
	guide.get_node("Body").process_mode = Node.PROCESS_MODE_DISABLED
	guide.badge.hide()
	_camera.face(HomeLayout.at(HomeLayout.RIFT) - _runner.global_position)
	_begin("leave")
	_hud.narrator.say("You followed him through the fracture. Your old life waited in silence.", 4.2)

## He goes first.
func _walk_out(delta: float) -> void:
	_camera.shot_share = move_toward(_camera.shot_share, 0.0, delta * 1.1)
	if _step > 1:
		return
	var share := smoothstep(0.2, 1.5, clock)
	var before := guide.position
	guide.position = HomeLayout.at(HomeLayout.STRANGER.lerp(HomeLayout.RIFT, share), 0.02)
	guide.rotation.y = lerp_angle(guide.rotation.y, _yaw(HomeLayout.STRANGER, HomeLayout.RIFT), 1.0 - exp(-7.0 * delta))
	_pose(before.distance_to(guide.position) / maxf(delta, 0.001), delta)
	if _step == 0 and clock > 1.35:
		_step = 1
		_room.rift.surge()
		guide.fade(false, 0.4)
	if _step == 1 and clock > 2.0 and _camera.shot_share <= 0.0:
		_step = 2
		_journey.pass_through(HomeLayout.at(HomeLayout.RIFT, 0.02), IslandAtlas.spot(IslandAtlas.HOME), RiftPassage.LIGHT, 1.8)

func _film_arrival(t: float) -> void:
	if _step == 0 and t > 0.5:
		_step = 1
		_hud.narrator.say("And your journey had only just begun.", 3.0)
	if _step == 1 and t > 3.2:
		_step = 2
		_hud.title_card("CHAPTER I", "The Awakening", GameTheme.HONEY)
	var spot := IslandAtlas.spot(IslandAtlas.HOME)
	var ahead := spot.facing()
	var right := ahead.cross(Vector3.UP)
	var start := _runner.global_position
	var up := smoothstep(0.6, 5.2, t)
	var at := (start - ahead * 3.0 - right * 0.9 + Vector3.UP * 1.8).lerp(start - ahead * 9.0 - right * 3.4 + Vector3.UP * 7.6, up)
	_camera.compose(at, (start + ahead * 6.0 + Vector3.UP * 1.6).lerp(start + ahead * 30.0 + Vector3.UP * 3.0, up), lerpf(58.0, 62.0, up))
	_camera.shot_share = minf(smoothstep(0.0, 0.7, t), 1.0 - smoothstep(ARRIVE_SECONDS - 1.6, ARRIVE_SECONDS, t))
	if t >= ARRIVE_SECONDS:
		_finish()
