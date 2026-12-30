class_name NightRun
extends Node3D
## One evening, thirty years ago. The light comes from the south and takes the
## ground with it, a boy with a lantern knows the way, and at the gate the
## memory stands still. TruthJourney sends the runner here and takes them back.

## A scene starts or ends. Meanwhile the runner does not listen to the keys.
signal staged(on: bool)
## A page is about to open, without stopping the world.
signal speaking
## There is nothing more to see.
signal over

const PLACE := NightLayout.ID
const DRONE := preload("res://assets/audio/beyond_drone.ogg")
const CHOIR := preload("res://assets/audio/beyond_choir.ogg")
const HUM := preload("res://assets/audio/astral_hum.wav")
const INTRO := 11.6
const TURN := 9.4
const SILENT := -60.0
## What the boy calls, and how far the runner is then.
const CALLS := [[-6.0, "Come on! They are at the gate!"], [-19.0, "They came to help us!"], [-33.0, "Jump over it!"], [-42.5, "Below the beam!"], [-53.0, "The road is breaking!"],
	[-71.0, "The bridge! Do not look down!"], [-112.0, "My father planted these."], [-137.0, "It is right behind us!"], [-151.0, "Up the hill!"], [-186.0, "There! Somebody is there!"]]
## What there is to see where the memory ends.
const LOOKS := {
	"hand": ["The hand on the ring", "You thought that they were closing it.\n\nThe stone below that hand is warm, and it trembles, as if something pushes from the other side. The fingers are not pushing back. They are holding the gate open.", "Look further"],
	"mark": ["The mark on their back", "It is as large as Tharser's. Half of it is gone. It did not break. Somebody cut it out, with a straight edge.\n\nThe other half still burns. It is the same blue as yours.", "Look further"],
	"gate": ["What is behind the gate", "There is no land behind it, and no sky. You look into it the way you look into a well.\n\nIt takes a while before you notice that it is looking back.", "Step away from it"]
}

@export_group("The light")
## Meters per second when it is close behind the runner, and when it is far away.
@export var near_speed := 4.3
@export var far_speed := 9.2
## How far behind a checkpoint it starts again after a fall.
@export var mercy := 25.0

## "" while nobody is here, else "intro", "run", "still" or "turn".
var scene := ""
var clock := 0.0
var world: NightWorld
var boy: MemoryBoy
var looked := {}
var targets := {}
var falls := 0
## Number of the last place in NightLayout.CHECKPOINTS.
var checkpoint := 0
## Somebody only wants to see a scene again. Nobody has to run.
var showing := false

var _runner: SunskipRunner
var _camera: FollowCamera
var _hud: GameHUD
var _valley: WillowRun
var _step := 0
var _called := 0
var _wait := -1.0
var _head := 0.0
var _drone := AudioStreamPlayer.new()
var _choir := AudioStreamPlayer.new()
var _hum := AudioStreamPlayer3D.new()

func setup(runner: SunskipRunner, camera: FollowCamera, hud: GameHUD, valley: WillowRun) -> void:
	_runner = runner
	_camera = camera
	_hud = hud
	_valley = valley
	for part: Array in [[_drone, DRONE], [_choir, CHOIR]]:
		var layer := (part[1] as AudioStreamOggVorbis).duplicate() as AudioStreamOggVorbis
		layer.loop = true
		part[0].stream = layer
		part[0].bus = &"Music"
		part[0].volume_db = SILENT
		add_child(part[0])
	_hum.stream = WorldAmbience.loop(HUM)
	_hum.bus = &"Effects"
	_hum.unit_size = 9.0
	_hum.max_distance = 60.0
	_hum.volume_db = 2.0
	add_child(_hum)

## Builds the evening while the runner is still talking to Owen.
func prepare(hurry := false) -> void:
	if world == null:
		world = NightWorld.new()
		add_child(world)
		world.hide()
		world.build(_valley.vegetation, hurry)
	elif hurry and not world.done:
		world.hurry()

func active() -> bool:
	return not scene.is_empty()

func staging() -> bool:
	return scene in ["intro", "turn"]

## The world is there before the runner is.
func enter() -> void:
	prepare(true)
	world.show()
	world.frozen = false
	world.lit = 0.0
	world.restore(NightLayout.LINE_START)
	world.drop_lights(0.0)
	world.turn_figure(0.0)
	world.gate_light.set_shader_parameter("watch", 0.0)
	if boy == null:
		boy = MemoryBoy.new()
		world.add_child(boy)
		boy.setup(_runner)
	boy.frozen = false
	boy.stand(NightLayout.START.y - 3.4)
	if targets.is_empty():
		_place_targets()
	for target: InteractionTarget in targets.values():
		target.enabled = false
	looked.clear()
	checkpoint = 0
	falls = 0
	_called = 0
	_wait = -1.0
	_head = 0.0

func begin() -> void:
	_begin("intro")

## The end of it once more: somebody at the gate hears a boy call, and turns
## around. The runner stands there already.
func show_turn() -> void:
	enter()
	showing = true
	world.restore(NightLayout.STOP + 26.0)
	world.lit = 1.0
	world.gate_light.set_shader_parameter("watch", 1.0)
	world.settle()
	world.frozen = true
	boy.stand(NightLayout.STOP - 2.6)
	boy.frozen = true
	_begin("turn")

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
	_camera.shot_share = 0.0
	_hud.set_scene(false)
	staged.emit(false)

## Everything in here goes back to where it came from.
func leave() -> void:
	if staging():
		_end_scene("")
	scene = ""
	showing = false
	_camera.shot_share = 0.0
	for target: InteractionTarget in targets.values():
		target.enabled = false
	if world != null:
		world.hide()
	_hud.narrator.hush()

func skip() -> void:
	match scene:
		"intro":
			_hud.title_card("", "")
			_hud.narrator.hush()
			world.drop_lights(1.0)
			world.lit = 1.0
			world.line = NightLayout.LINE_START - 2.0
			_run()
		"turn":
			_hud.narrator.hush()
			over.emit()

func _place_targets() -> void:
	var gate := Vector3(NightLayout.GATE.x, NightLayout.TERRACE, NightLayout.GATE.y)
	for part: Array in [["hand", Vector3(3.0, 1.1, 1.5)], ["mark", Vector3(0.9, 1.1, 3.0)], ["gate", Vector3(-1.5, 1.1, 1.6)]]:
		var target := preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
		target.title = LOOKS[part[0]][0]
		target.speaker = "A memory"
		target.prompt = "Look at %s" % {"hand": "the hand", "mark": "the mark", "gate": "what is behind the gate"}[part[0]]
		target.accent = MarkEmblem.LINE
		target.reach = 1.75
		target.position = gate + part[1]
		target.enabled = false
		target.set_meta(&"memory", part[0])
		world.add_child(target)
		targets[part[0]] = target

## Whether this belongs to the evening. Then it has been dealt with.
func open(target: InteractionTarget) -> bool:
	if not target.has_meta(&"memory"):
		return false
	if scene != "still":
		return true
	var id := str(target.get_meta(&"memory"))
	looked[id] = true
	speaking.emit()
	_hud.narrator.hush()
	_hud.play_page()
	if id == "gate":
		create_tween().tween_method(func(share: float) -> void: world.gate_light.set_shader_parameter("watch", share), 0.0, 1.0, 1.8).set_trans(Tween.TRANS_SINE)
	_hud.show_dialogue(target, LOOKS[id][1], [[LOOKS[id][2], _hud.close_dialogue]])
	return true

## Back to the last place that held, with the light a good way behind it.
func after_fall(spot: Vector3) -> Vector3:
	if not active():
		return spot
	falls += 1
	var back: Vector2 = NightLayout.CHECKPOINTS[checkpoint]
	if scene == "run":
		world.restore(minf(NightLayout.LINE_START, back.y + mercy))
		boy.stand(back.y - 5.0)
	return NightLayout.at(back, 0.05)

func _process(delta: float) -> void:
	_listen(delta)
	if scene.is_empty():
		return
	clock += delta
	match scene:
		"intro":
			_show_intro(delta)
		"run":
			boy.run(delta, NightLayout.local(_runner.get_global_transform_interpolated().origin))
		"still":
			_look_around(delta)
		"turn":
			_show_turn()

func _physics_process(delta: float) -> void:
	# In a world with friends nothing stops while a page is open, but this does.
	if scene != "run" or _runner.carried or not _hud.page.is_empty():
		return
	var at := NightLayout.local(_runner.global_position)
	var ahead := world.line - at.z
	var speed := lerpf(near_speed, far_speed, smoothstep(9.0, 34.0, ahead))
	if at.z > -12.0 and clock < 7.0 and falls == 0:
		# A moment to understand what is happening.
		speed = 2.2
	world.line = maxf(NightLayout.STOP + 4.0, world.line - speed * delta)
	if _runner.is_on_floor():
		while checkpoint < NightLayout.CHECKPOINTS.size() - 1 and at.z < NightLayout.CHECKPOINTS[checkpoint + 1].y + 1.5:
			checkpoint += 1
	while _called < CALLS.size() and at.z < CALLS[_called][0]:
		boy.call_out(CALLS[_called][1])
		_called += 1
	if at.z < NightLayout.STOP and _runner.is_on_floor():
		_stand_still()

# --- The evening ---

func _shot(at: Vector3, look: Vector3, fov: float) -> void:
	_camera.compose(world.to_global(at), world.to_global(look), fov)
	_camera.shot_share = 1.0

func _show_intro(delta: float) -> void:
	var t := clock
	var cues := [
		[0.5, func() -> void: _hud.title_card("THE LAST EVENING", "The north quarter of Willow Run, thirty years ago", MarkEmblem.LINE)],
		[4.1, func() -> void: _hud.narrator.say("Seven lights came down behind the hill.", 3.0)],
		[7.6, func() -> void: _hud.narrator.say("And behind you, somebody drew a line.", 3.4)],
		[8.3, func() -> void: _hud.play_sound(preload("res://assets/audio/awakening_rise.wav"))]]
	while _step < cues.size() and t >= cues[_step][0]:
		(cues[_step][1] as Callable).call()
		_step += 1
	world.drop_lights(clampf((t - 3.9) / 3.6, 0.0, 1.0))
	world.lit = smoothstep(8.0, 9.6, t)
	boy.run(delta, NightLayout.local(_runner.global_position))
	if t < 3.7:
		var near := smoothstep(0.0, 3.7, t)
		_shot(Vector3(3.6 - 0.8 * near, 1.9, 3.4 - 0.9 * near), Vector3(-1.8, 1.5, -14.0), 58.0)
	elif t < 7.4:
		var rise := smoothstep(3.7, 7.4, t)
		_shot(Vector3(-2.5, 6.6 + 4.5 * rise, 6.0 + 3.0 * rise), Vector3(0.0, 14.0 - 5.0 * rise, -130.0), 42.0)
	else:
		var near := smoothstep(7.4, INTRO, t)
		_shot(Vector3(-2.2, 2.0, -9.4 + 1.2 * near), Vector3(0.8, 2.2, 30.0), 52.0)
	if t >= INTRO:
		world.line = NightLayout.LINE_START - 2.0
		_run()

func _run() -> void:
	if showing:
		over.emit()
		return
	_camera.face(Vector3.FORWARD)
	_camera.settle(_runner.global_position)
	_end_scene("run")
	boy.call_out("Run!", 1.8)

## He never saw more than this, but you are closer than he was.
func _stand_still() -> void:
	scene = "still"
	clock = 0.0
	world.frozen = true
	boy.frozen = true
	checkpoint = NightLayout.CHECKPOINTS.size() - 1
	_hud.play_sound(preload("res://assets/audio/clock_stop.wav"))
	_hud.narrator.say("Here the memory stands still. He never came any closer. You can.", 4.6)
	for target: InteractionTarget in targets.values():
		target.enabled = true

func _look_around(delta: float) -> void:
	if looked.size() < LOOKS.size() or not _hud.page.is_empty():
		return
	if _wait < 0.0:
		_wait = 0.7
	_wait -= delta
	if _wait <= 0.0:
		for target: InteractionTarget in targets.values():
			target.enabled = false
		_begin("turn")

func _show_turn() -> void:
	var t := clock
	var cues := [
		[0.3, func() -> void: _hud.narrator.say("He called out to them, that night.", 2.7)],
		[3.3, func() -> void: _hud.narrator.say("They heard him. He always said that they heard him.", 3.6)],
		[7.6, func() -> void: _hud.play_sound(preload("res://assets/audio/crystal_break.wav"))]]
	while _step < cues.size() and t >= cues[_step][0]:
		(cues[_step][1] as Callable).call()
		_step += 1
	world.turn_figure(smoothstep(2.6, 5.6, t))
	var gate := Vector3(NightLayout.GATE.x, NightLayout.TERRACE, NightLayout.GATE.y)
	var face := gate + Vector3(0.95, 2.16, 1.1)
	if t < 2.4:
		var near := smoothstep(0.0, 2.4, t)
		_shot(gate + Vector3(-1.9, 1.9, 7.2 - 1.2 * near), gate + Vector3(0.5, 1.7, 0.0), 46.0)
	else:
		var near := smoothstep(2.4, 7.4, t)
		_shot(gate + Vector3(-0.9 + 0.25 * near, 2.0 + 0.1 * near, 4.6 - 1.7 * near), face, 38.0 - 7.0 * near)
	if t > 7.6 and world.frozen:
		world.shatter()
	if t >= TURN:
		over.emit()

func _listen(delta: float) -> void:
	var inside := active()
	var fear := 0.0
	if scene == "run":
		fear = 1.0 - smoothstep(8.0, 30.0, world.line - NightLayout.local(_runner.global_position).z)
	_level(_drone, (0.55 if scene != "still" else 0.30) if inside else 0.0, delta)
	_level(_choir, {"intro": 0.35, "run": 0.18 + 0.35 * fear, "still": 0.50, "turn": 0.75}.get(scene, 0.0), delta)
	var wanted := inside and world != null and world.lit > 0.05 and not world.frozen
	if wanted:
		_hum.global_position = world.to_global(Vector3(NightLayout.local(_runner.global_position).x, NightLayout.ground(Vector2(0.0, world.line)) + 1.0, world.line))
	if wanted != _hum.playing:
		_hum.playing = wanted

func _level(part: AudioStreamPlayer, share: float, delta: float) -> void:
	var now := db_to_linear(part.volume_db) if part.playing else 0.0
	now = move_toward(now, share, delta * 0.5)
	if now <= 0.002 and share <= 0.0:
		if part.playing:
			part.stop()
		return
	part.volume_db = linear_to_db(maxf(now, 0.001))
	if not part.playing:
		part.play()
