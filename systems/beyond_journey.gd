class_name BeyondJourney
extends Node3D
## The road to magic: the violet rift beside Owen, the first look at The
## Beyond, the wizard, and the awakening. The crossing itself is the same one
## that Tharser uses.

## A scene starts or ends. Meanwhile the runner does not listen to the keys.
signal staged(on: bool)
## A conversation or an explanation is about to open, without stopping the world.
signal speaking

const CROSS_SOUND := preload("res://assets/audio/violet_cross.wav")
const RISE_SOUND := preload("res://assets/audio/awakening_rise.wav")
const BURST_SOUND := preload("res://assets/audio/awakening_burst.wav")
const PLACE := BeyondLayout.ID
const TITLE := "THE BEYOND"
const MOTTO := "Where the laws of reality cease to exist."

@export_group("Rift")
## How close the runner has to be to see it tear open for the first time.
@export var in_sight := 45.0
@export var first_wait := 1.6
@export var crossing_slowness := 2.1
@export_group("Scenes")
@export var arrival_seconds := 10.0
@export var ritual_seconds := 14.6

## The scene that plays now: "", "arrival" or "ritual".
var scene := ""
var clock := 0.0
## Somebody only wants to see a scene again. Nothing is told, saved or explained.
var showing := false
var outer := VioletRift.new()
var inner := VioletRift.new()
var ambience := BeyondAmbience.new()

var _runner: SunskipRunner
var _camera: FollowCamera
var _hud: GameHUD
var _journey: TutorialJourney
var _progress: ParkourProgress
var _magic: MagicMastery
var _beyond: TheBeyond
var _wizard: BeyondWizard
var _voice := AudioStreamPlayer.new()
var _muffle := AudioEffectLowPassFilter.new()
var _muffled := 0.0
var _wait := 0.0
var _crossing := false
var _talking := false
var _after := Callable()
var _burst := false
## The circle that draws itself around the runner.
var _figure: Node3D
var _announced := false
var _from := Vector3.ZERO
var _from_yaw := 0.0
var _gather := CPUParticles3D.new()

func setup(runner: SunskipRunner, camera: FollowCamera, progress: ParkourProgress, hud: GameHUD, journey: TutorialJourney, valley: WillowRun) -> void:
	_runner = runner
	_camera = camera
	_hud = hud
	_journey = journey
	_progress = progress
	_magic = progress.magic
	_beyond = valley.beyond
	_wizard = _beyond.wizard
	_wait = first_wait
	var forge := BeyondForge.new(97)
	outer.name = "Violet rift"
	inner.name = "Violet rift back"
	for door: VioletRift in [outer, inner]:
		add_child(door)
	outer.setup("The violet rift", "Step into the violet rift", forge)
	inner.setup("The violet rift", "Return to Willow Run", forge)
	var step := BeyondLayout.DOORSTEP - BeyondLayout.DOOR
	outer.stand(ExpansionLayout.ground(BeyondLayout.DOOR), atan2(step.x, step.y))
	inner.stand(BeyondLayout.at(BeyondLayout.RIFT), PI)
	add_child(ambience)
	ambience.setup(_beyond)
	_voice.bus = &"Effects"
	_voice.max_polyphony = 3
	add_child(_voice)
	_muffle.cutoff_hz = 20500.0
	AudioServer.add_bus_effect(0, _muffle)
	AudioServer.set_bus_effect_enabled(0, _muffle_index(), false)
	_prepare_gathering()
	_magic.restored.connect(_refresh)
	journey.passage.finished.connect(_on_crossed)
	journey.entered.connect(func(_place: String) -> void: _refresh())
	_refresh()

func _exit_tree() -> void:
	if _muffle_index() >= 0:
		AudioServer.remove_bus_effect(0, _muffle_index())

func here() -> bool:
	return _journey.place == PLACE

func staging() -> bool:
	return not scene.is_empty()

## Whether this target belongs to the road to magic. Then it has been dealt with.
func open(target: InteractionTarget) -> bool:
	if target == outer.target:
		cross(IslandAtlas.spot(PLACE), outer)
	elif target == inner.target:
		cross(BeyondLayout.doorstep(), inner)
	else:
		return false
	return true

func is_wizard(target: InteractionTarget) -> bool:
	return target == _wizard.target

func wizard_target() -> InteractionTarget:
	return _wizard.target

# --- Seen again ---

## Plays "arrival" or "ritual" once more, for a runner who is in The Beyond
## already. Where they stand now is where the ritual walks away from.
func show_again(which: String) -> void:
	let_go()
	showing = true
	_refresh()
	if which == "ritual":
		_from = _runner.global_position
		_runner.carried = true
		_runner.reset_motion()
		_wizard.talk()
	_begin(which)

## The rift beside Owen tears open as if nobody had ever seen it.
func show_opening() -> void:
	let_go()
	showing = true
	outer.close()
	outer.process_mode = Node.PROCESS_MODE_INHERIT
	outer.unfold()
	_hud.on_violet_rift()

## Through that rift, and on to the first sight of the island.
func show_crossing() -> void:
	let_go()
	showing = true
	outer.close()
	outer.show_open()
	_refresh()
	cross(IslandAtlas.spot(PLACE), outer)

## Whether something of it is still going on.
func busy() -> bool:
	return staging() or _crossing

## Ends whatever goes on here, without anything that comes after it.
func let_go() -> void:
	_crossing = false
	_hud.rift_veil.dust = false
	_talking = false
	_after = Callable()
	if staging():
		showing = true
		_finish()
	showing = false
	_refresh()

func cross(spot: IslandAtlas.Spot, door: VioletRift) -> void:
	if not door.opened or staging():
		return
	_hud.rift_veil.dust = true
	if not _journey.pass_through(door.global_position, spot, RiftPassage.VIOLET_LIGHT, crossing_slowness):
		_hud.rift_veil.dust = false
		return
	_crossing = true
	door.surge()
	_play(CROSS_SOUND, -4.0)

# --- The rift ---

## The doors, the light of the runes and the sound follow the save.
func _refresh() -> void:
	var open_now := _magic.rift_open or _magic.practice or showing and outer.opened
	if open_now and not outer.opened:
		outer.show_open()
	elif not open_now and outer.opened:
		outer.close()
	if not inner.opened:
		inner.show_open()
	outer.visible = outer.opened and not here()
	outer.process_mode = Node.PROCESS_MODE_INHERIT if outer.visible else Node.PROCESS_MODE_DISABLED
	inner.visible = here()
	inner.process_mode = Node.PROCESS_MODE_INHERIT if inner.visible else Node.PROCESS_MODE_DISABLED
	ambience.here = here()
	if scene != "ritual":
		_beyond.awake = 1.0 if _magic.awakened and not showing else 0.0
		_beyond.wave = -1.0

func _watch_the_lessons(delta: float) -> void:
	if _magic.rift_open or _magic.practice or not _progress.tutorial_done() or not _progress.chronicle.has("sent"):
		return
	if _journey.place != TutorialJourney.HOME or _journey.travelling or not _hud.page.is_empty() or _hud.announcing():
		return
	if _runner.global_position.distance_to(outer.global_position) > in_sight:
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_magic.open_rift()
	outer.process_mode = Node.PROCESS_MODE_INHERIT
	outer.unfold()
	_hud.on_violet_rift()

func _on_crossed() -> void:
	if not _crossing:
		return
	_crossing = false
	_hud.rift_veil.dust = false
	if not here():
		return
	if _magic.arrived and not showing:
		_hud.title_card(TITLE, MOTTO)
	else:
		_begin("arrival")

# --- Scenes ---

func _begin(name: String) -> void:
	scene = name
	clock = 0.0
	_burst = false
	_announced = false
	_hud.set_scene(true)
	staged.emit(true)

func _finish() -> void:
	var ended := scene
	var shown := showing
	scene = ""
	showing = false
	_camera.shot_share = 0.0
	_hud.set_scene(false)
	ambience.hush = 0.0
	_beyond.flow = 1.0
	_beyond.energy = 1.0
	_beyond.wave = -1.0
	_beyond.orbit(0.0)
	_beyond.awake = 1.0 if _magic.awakened else 0.0
	_gather.emitting = false
	ArcaneShow.give_back(_figure)
	_figure = null
	_runner.visual.offering = 0.0
	_runner.carried = false
	staged.emit(false)
	if shown:
		_hud.title_card("", "")
		_wizard.rest()
	elif ended == "arrival":
		_magic.arrive()
	else:
		_wizard.talk()
		_explain_first()

## Goes straight to the end. What the scene had to do is still done.
func skip() -> void:
	if scene == "arrival":
		_hud.title_card("", "")
		_finish()
	elif scene == "ritual":
		if not _burst:
			_awaken()
		_runner.global_position = _circle()
		_finish()

func _process(delta: float) -> void:
	_watch_the_lessons(delta)
	_sound_of_crossing(delta)
	if scene == "arrival":
		clock += delta
		_show_arrival()
	elif scene == "ritual":
		clock += delta
		_show_ritual()
	else:
		_follow_talk(delta)

func _sound_of_crossing(delta: float) -> void:
	var wanted := _camera.pull if _crossing and not _journey.passage.went_through else 0.0
	_muffled = wanted if wanted > _muffled else move_toward(_muffled, wanted, delta * 0.55)
	var index := _muffle_index()
	if AudioServer.is_bus_effect_enabled(0, index) != (_muffled > 0.01):
		AudioServer.set_bus_effect_enabled(0, index, _muffled > 0.01)
	_muffle.cutoff_hz = 20500.0 * pow(0.022, smoothstep(0.0, 1.0, _muffled))

## The first time the island introduces itself. After that only its name does.
func _show_arrival() -> void:
	if not _announced and clock > 3.6:
		_announced = true
		_hud.title_card(TITLE, MOTTO)
	var t := clock
	var middle := BeyondLayout.platform_center()
	var start := _runner.global_position
	# Low beside the runner, then up and over the water towards the circle.
	var a := start + Vector3(1.7, 0.75, 1.5)
	var look_a := start + Vector3(-0.7, 1.75, -7.0)
	var b := start + Vector3(-0.6, 4.7, -1.2)
	var look_b := middle + Vector3(0.0, 2.9, 0.0)
	var c := middle + Vector3(-1.9, 2.0, 9.4)
	var look_c := middle + Vector3(0.0, 2.35, 0.0)
	var up := smoothstep(1.2, 4.0, t)
	var over := smoothstep(4.0, 8.2, t)
	var at := a.lerp(b, up).lerp(c, over)
	_camera.compose(at, look_a.lerp(look_b, smoothstep(1.0, 4.2, t)).lerp(look_c, over), lerpf(62.0, 46.0, over))
	_camera.shot_share = minf(smoothstep(0.0, 0.5, t), 1.0 - smoothstep(arrival_seconds - 1.7, arrival_seconds, t))
	if t >= arrival_seconds:
		_finish()

func _circle() -> Vector3:
	var place := BeyondLayout.CENTER + BeyondLayout.CIRCLE
	return Vector3(place.x, BeyondLayout.PLATFORM_TOP + 0.02, place.y)

## Everything that happens is a function of the clock, so nothing gets lost.
func _show_ritual() -> void:
	var t := clock
	var calm := smoothstep(9.9, 12.6, t)
	_beyond.awake = lerpf(0.0, 0.36, smoothstep(2.4, 8.6, t)) if not _burst else lerpf(0.36, 1.0, smoothstep(9.9, 11.9, t))
	_beyond.flow = lerpf(1.0 - smoothstep(4.0, 5.4, t), 1.0, calm)
	_beyond.orbit(smoothstep(3.0, 6.0, t) * (1.0 - calm))
	_beyond.energy = 1.0 + 1.7 * smoothstep(5.0, 9.8, t) * (1.0 - smoothstep(9.9, 12.8, t))
	_beyond.wave = (t - 9.9) * 15.0 if t > 9.9 else -1.0
	ambience.hush = lerpf(smoothstep(2.8, 5.2, t) * 0.96, 0.0, smoothstep(10.6, 13.4, t))
	_runner.mark.resonance = smoothstep(1.4, 2.6, t)
	if t > 2.2 and t < 10.4:
		_runner.mark.flare(0.45 + 0.75 * smoothstep(2.2, 9.0, t))
	_runner.visual.offering = smoothstep(5.0, 7.6, t) * (1.0 - smoothstep(11.0, 12.6, t))
	_gather.emitting = t > 5.2 and t < 9.5
	if t > 1.6:
		_wizard.cast()
	if t > 2.7 and not _burst and _figure == null:
		_figure = ArcaneShow.borrow("ritual", self)
		if _figure != null:
			_figure.global_transform = Transform3D(Basis.from_scale(Vector3.ONE * 1.35), _circle())
	if not _announced and t > 3.4:
		_announced = true
		_play(RISE_SOUND, -5.0)
	if not _burst and t > 9.9:
		_awaken()
	_film_ritual(t)
	if t >= ritual_seconds:
		_finish()

func _film_ritual(t: float) -> void:
	var middle := BeyondLayout.platform_center()
	var beside := [Vector3(3.6, 1.7, 6.6), Vector3(0.0, 1.45, 1.2), 46.0]
	var neck := [Vector3(0.62, 1.95, 4.75), Vector3(-0.05, 1.62, 2.4), 36.0]
	var turn := lerpf(0.75, -0.62, smoothstep(4.2, 9.9, t))
	var away := lerpf(8.3, 7.2, smoothstep(6.0, 9.8, t))
	var around := [Vector3(sin(turn) * away, lerpf(1.3, 2.5, smoothstep(4.4, 9.6, t)), 1.4 + cos(turn) * away), Vector3(0.0, 2.05, 1.4), 54.0]
	var wide := [Vector3(-3.0, 6.0, 15.2), Vector3(0.0, 1.8, 0.0), 60.0]
	var shot := beside.duplicate()
	for step: Array in [[neck, 2.0, 3.0], [around, 4.1, 5.4], [wide, 9.95, 11.6]]:
		var share := smoothstep(step[1], step[2], t)
		for i in 3:
			shot[i] = lerp(shot[i], step[0][i], share)
	# The ground shakes a little under all that power.
	var shake := 0.05 * smoothstep(7.0, 9.8, t) * (1.0 - smoothstep(10.0, 11.0, t)) if _camera.motion_effects else 0.0
	shot[0] += Vector3(sin(t * 41.0), cos(t * 37.0), 0.0) * shake
	_camera.compose(middle + shot[0], middle + shot[1], shot[2])
	_camera.shot_share = minf(smoothstep(0.0, 1.1, t), 1.0 - smoothstep(ritual_seconds - 1.1, ritual_seconds, t))

func _awaken() -> void:
	_burst = true
	if not showing:
		_magic.awaken()
		_progress.chronicle.note("magic")
		_progress.save_now()
	_hud.on_awakening()
	_hud.flash(Color(0.62, 0.86, 1.0, 0.75))
	_play(BURST_SOUND, -1.0)
	ArcaneShow.play("astral_rise", _circle(), 1.7)
	_runner.mark.awaken()

func _physics_process(delta: float) -> void:
	if scene != "ritual":
		return
	# Into the circle, and for a moment off the ground.
	var goal := _circle()
	var t := clock
	var walk := clampf(t / 1.8, 0.0, 1.0)
	var way := (goal - _from) * Vector3(1, 0, 1)
	var before := _runner.global_position
	var at := _from.lerp(goal, smoothstep(0.0, 1.0, walk))
	if walk < 1.0:
		var floor_there := BeyondLayout.floor_at(BeyondLayout.local(Vector2(at.x, at.z)))
		at.y = floor_there + 0.02
	at.y += 0.55 * smoothstep(6.4, 9.0, t) * (1.0 - smoothstep(10.4, 12.0, t)) + 0.03 * sin(t * 2.0) * smoothstep(6.4, 9.0, t) * (1.0 - smoothstep(10.4, 11.4, t))
	_runner.global_position = at
	_runner.velocity = Vector3.ZERO
	_runner.mode = RunnerMotor.Mode.GROUND
	_runner.ground_speed = Vector2(at.x - before.x, at.z - before.z).length() / delta if walk < 1.0 else 0.0
	var yaw := atan2(-way.x, -way.z) if walk < 0.75 and way.length() > 0.6 else 0.0
	_runner.visual.rotation.y = lerp_angle(_runner.visual.rotation.y, yaw, 1.0 - exp(-7.0 * delta))

# --- The wizard ---

## The camera looks over the runner's shoulder while the two of them talk.
func _follow_talk(delta: float) -> void:
	var talking := _talking and _hud.page == "dialogue"
	if _talking and not talking:
		_talking = false
		if _hud.page.is_empty():
			_wizard.rest()
	if _after.is_valid() and _hud.page != "primer":
		var next := _after
		_after = Callable()
		next.call()
		return
	var share := move_toward(_camera.shot_share, 1.0 if talking or _hud.page == "primer" and here() else 0.0, delta * 1.15)
	if share <= 0.0 and _camera.shot_share <= 0.0:
		return
	if talking:
		var eyes := _wizard.face()
		var way := (_runner.global_position - _wizard.global_position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.2 else Vector3.BACK
		var side := Vector3.UP.cross(way)
		_camera.compose(_runner.global_position + way * 1.55 + side * 0.85 + Vector3.UP * 1.72, eyes - Vector3.UP * 0.95, 46.0)
	_camera.shot_share = share

func talk() -> void:
	speaking.emit()
	_talking = true
	_wizard.talk()
	_hud.play_voice(GameHUD.GREET, 0.62)
	_face_wizard()
	if not _magic.awakened:
		if _magic.practice:
			_say("You are not really here. Come back as yourself, and I will wake what sleeps in you.", [["I will", _hud.close_dialogue]])
			return
		_magic.meet()
		if _progress.chronicle.has("sent") and _progress.chronicle.tell("wizard_knows"):
			_say("The red one sent you. He still walks as if somebody is watching him.\n\nCome closer. The rain does not mind.",
				[["He says that you can teach me magic", _first_words], ["Not now", _hud.close_dialogue]])
			return
		_first_words()
	elif not _magic.explained:
		_say("Your hands are warm. Good. Let me show you what woke up in them.",
			[["Show me", _explain_first], ["Later", _hud.close_dialogue]])
	else:
		_talk_as_friends()

func _first_words() -> void:
	_say("You believe you have come here to learn magic.\n\nYou are mistaken.",
		[["Then why am I here?", _tell_mark], ["Not now", _hud.close_dialogue]])

func _talk_as_friends() -> void:
	var words := "The rain knows you now. It moves out of your way."
	if _magic.level >= _magic.rules.top_level:
		words = "Ten times you grew, and ten times the stones answered. Now you can put your body down like a coat, and pick it up again."
	elif _magic.level >= 5:
		words = "I could feel you from here. Your fire no longer stops at the one it touches. Mind who stands beside them."
	elif _magic.level > 1:
		words = "You have thrown fire in anger, and you came back calm. That is the harder half of it."
	var choices := [["Where can I use it?", _tell_where], ["Explain magic again", explain], ["Who are you?", _tell_self], ["Goodbye", _hud.close_dialogue]]
	if _magic.owns("astral_form"):
		choices.push_front(["What is the Astral Form?", _tell_astral])
	if _progress.chronicle.has("sent"):
		choices.insert(choices.size() - 1, ["What did Tharser answer wrong?", _tell_answer])
	_say(words, choices)

func _tell_mark() -> void:
	_say("Magic has been waiting for you since before your first breath.\n\nI know that blue light in your neck. You were born with it, and with everything it can do. It is not empty. It sleeps.",
		[["Wake it up", awaken], ["What will happen to me?", _tell_fear], ["I am not ready", _hud.close_dialogue]])

func _tell_fear() -> void:
	_say("The rain will stop to look at you. The stones will rise. It will be over before you can be afraid.\n\nStep into the circle, and keep your eyes on me.",
		[["Step into the circle", awaken], ["I am not ready", _hud.close_dialogue]])

func _tell_where() -> void:
	var words := "The Hollow drink the life out of Wellspring. The red one with the rift can bring you there.\n\nFire reaches them before they can touch you."
	if _progress.phase < 2:
		words = "Against the Hollow. You will meet them once your mark has gathered the light of three golden suns.\n\nUntil then, throw your fire at the stones. They have patience."
	_say(words, [["I will show them", _hud.close_dialogue], ["Explain magic again", explain]])

func _tell_self() -> void:
	_say("Somebody who sat down for a moment, before your islands had names.\n\nI had a name as well. The rain has it now.",
		[["Where can I use my magic?", _tell_where], ["Rest well", _hud.close_dialogue]])

func _tell_answer() -> void:
	_say("I asked him what he would do with it. He said: win.\n\nThat is a fine answer for a soldier. I waited for the rain to move. It did not.",
		[["What should he have said?", _tell_right_answer], ["I see", _hud.close_dialogue]])

func _tell_right_answer() -> void:
	_say("Nothing. Whoever knows the answer is in no hurry to give it.\n\nI never asked you anything. Did you notice?",
		[["I did", _hud.close_dialogue]])

func _tell_astral() -> void:
	_say("What you are without the weight. Skin, bone, breath: you leave them for a moment, and only the light goes on.\n\nThe Hollow close their mouths on nothing. The air carries you. And your fire remembers what color it was.",
		[["How long can I stay?", _tell_length], ["I am ready", _hud.close_dialogue]])

func _tell_length() -> void:
	_say("Five breaths. Then the body wants its owner back, and it does not ask how high you are.\n\nRest, and the light returns. Those who practice for an age or two hardly come down at all.",
		[["Five breaths", _hud.close_dialogue]])

func _say(text: String, choices: Array) -> void:
	if _hud.page == "dialogue":
		_hud.play_voice(GameHUD.REPLY, 0.62)
	_hud.show_dialogue(_wizard.target, text, choices)

func _face_wizard() -> void:
	var way := _wizard.global_position - _runner.global_position
	_runner.visual.rotation.y = atan2(-way.x, -way.z)

## The awakening. Only a save without magic gets here.
func awaken() -> void:
	if _magic.awakened or _magic.practice or staging():
		return
	_journey.departing.emit()
	_talking = false
	_from = _runner.global_position
	_runner.carried = true
	_runner.reset_motion()
	_wizard.talk()
	_begin("ritual")

func _explain_first() -> void:
	explain(_last_words)

func explain(after := Callable()) -> void:
	_talking = false
	speaking.emit()
	_hud.show_primer(_wizard.target)
	_after = after if after.is_valid() else talk

func _last_words() -> void:
	_magic.explain()
	speaking.emit()
	_talking = true
	_wizard.talk()
	_face_wizard()
	_say("Your power will grow through experience. Every spell you master brings you closer to understanding what you truly are.",
		[["Thank you", _hud.close_dialogue], ["Where can I use it?", _tell_where]])

# --- Parts ---

## Light that comes from all sides to the one in the circle.
func _prepare_gathering() -> void:
	var chip := SphereMesh.new()
	chip.radial_segments = 4
	chip.rings = 1
	chip.radius = 0.022
	chip.height = 0.16
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.55, 1.35, 1.9)
	chip.material = glow
	_gather.mesh = chip
	_gather.amount = 110
	_gather.lifetime = 1.35
	_gather.emitting = false
	_gather.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_gather.emission_sphere_radius = 4.6
	_gather.gravity = Vector3.ZERO
	_gather.radial_accel_min = -7.5
	_gather.radial_accel_max = -5.0
	_gather.tangential_accel_min = 0.6
	_gather.tangential_accel_max = 1.8
	_gather.particle_flag_align_y = true
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.4, 1.0))
	fade.add_point(Vector2(0.95, 0.2))
	fade.add_point(Vector2(1.0, 0.0))
	_gather.scale_amount_curve = fade
	_gather.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_gather.position = _circle() + Vector3.UP * 1.5
	add_child(_gather)

func _play(sound: AudioStream, volume: float) -> void:
	_voice.stream = sound
	_voice.volume_db = volume
	_voice.play()

func _muffle_index() -> int:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			return i
	return -1
