class_name MemoryBoy
extends Node3D
## Owen as a boy, with the lantern in his hand. He knows the way to the gate and
## stays a little ahead of whoever runs with him.

const PERSON := preload("res://scenes/trail_npc.tscn")
const PROFILE := preload("res://resources/folk/young_owen.tres")
const STEP := 0.25
## Meters he likes to be ahead, and how fast he can be.
const LEAD := 7.5
const FASTEST := 10.6
const HOP := 0.85
## Where he goes: x and y in NightLayout, from south to north.
const LANE := [Vector2(1.5, 4.0), Vector2(1.6, -4.0), Vector2(2.5, -11.0), Vector2(2.4, -15.5), Vector2(1.2, -22.0), Vector2(0.9, -34.0), Vector2(0.8, -70.0),
	Vector2(0.5, -77.0), Vector2(0.9, -85.0), Vector2(-0.8, -93.0), Vector2(0.4, -101.0), Vector2(0.4, -110.0), Vector2(1.0, -118.0), Vector2(1.0, -150.0),
	Vector2(1.0, -204.0), Vector2(-1.5, -211.6)]
## What stands in the way, and how much room it takes.
const HURDLES := [Vector2(-38.2, 0.75), Vector2(-122.4, 0.72), Vector2(-130.8, 0.73)]
## Where he has to bend: from and to.
const LOW := Vector2(-44.6, -47.9)
const LAST := -211.6

var body: TrailNPC
var place := 0.0
var speed := 0.0
var frozen := false
var _way := PackedVector3Array()
var _flying := PackedByteArray()
var _lamp: Node3D

func setup(watcher: Node3D) -> void:
	name = "Young Owen"
	body = PERSON.instantiate() as TrailNPC
	body.profile = PROFILE
	body.watcher = watcher
	add_child(body)
	body.set_process(false)
	body.target.enabled = false
	body.badge.hide()
	body.get_node("Body").process_mode = Node.PROCESS_MODE_DISABLED
	_lamp = HeldThings.lantern(self, Vector3.ZERO, 1.25, HeldThings.BLUE, 1.5)
	HeldThings.give(body.model, HeldThings.RIGHT_HAND, _lamp)
	_lamp.position = Vector3(0.0, -0.36, 0.0)
	body.model.carries_right = true
	_find_way()
	stand(NightLayout.START.y - 4.0)

func _find_way() -> void:
	var south: float = LANE[0].y
	var count := ceili((south - LAST) / STEP) + 1
	for i in count:
		var y := south - i * STEP
		var x := _lane(y)
		var slab := NightLayout.slab_at(Vector2(x, y))
		_way.push_back(Vector3(x, slab.top if slab != null else NAN, y))
		_flying.push_back(0)
	# A jump over everything that is not there.
	var i := 0
	while i < count:
		if not is_nan(_way[i].y):
			i += 1
			continue
		var from := maxi(i - 2, 0)
		while i < count and is_nan(_way[i].y):
			i += 1
		_arc(from, mini(i + 1, count - 1), HOP)
	# And one up every ledge.
	for k in range(1, count):
		if _way[k].y - _way[k - 1].y > 0.5 and _flying[k] == 0:
			_arc(maxi(k - 4, 0), mini(k + 1, count - 1), 0.45)
	for hurdle: Vector2 in HURDLES:
		var middle := roundi((south - hurdle.x) / STEP)
		_arc(middle - 7, middle + 7, hurdle.y + 0.55)

func _arc(from: int, to: int, high: float) -> void:
	var a := _way[from].y
	var b := _way[to].y
	for k in range(from, to + 1):
		var t := float(k - from) / (to - from)
		_way[k].y = lerpf(a, b, t) + 4.0 * high * t * (1.0 - t)
		_flying[k] = 1 if k > from and k < to else 0

func _lane(y: float) -> float:
	for i in range(1, LANE.size()):
		if y >= LANE[i].y:
			return lerpf(LANE[i - 1].x, LANE[i].x, smoothstep(LANE[i - 1].y, LANE[i].y, y))
	return LANE[-1].x

func _at(y: float) -> Vector3:
	var exact := clampf((LANE[0].y - y) / STEP, 0.0, _way.size() - 1.001)
	return _way[int(exact)].lerp(_way[int(exact) + 1], exact - floorf(exact))

func in_the_air() -> bool:
	return _flying[clampi(roundi((LANE[0].y - place) / STEP), 0, _flying.size() - 1)] == 1

## Puts him down here at once.
func stand(y: float) -> void:
	place = clampf(y, LAST, LANE[0].y)
	speed = 0.0
	body.position = _at(place)
	body.rotation.y = 0.0

## `runner` is where the runner is, in NightLayout.
func run(delta: float, runner: Vector3) -> void:
	if frozen:
		return
	var wanted := maxf(LAST, runner.z - LEAD)
	var flying := in_the_air()
	var going := clampf((place - wanted) * 1.7, 0.0, FASTEST)
	# Nobody stops halfway through a jump.
	speed = maxf(speed, 4.0) if flying else move_toward(speed, going, delta * 22.0)
	var before := body.position
	place = maxf(LAST, place - speed * delta)
	body.position = _at(place)
	var moved := body.position - before
	var yaw := body.rotation.y
	if speed > 0.6:
		yaw = atan2(-moved.x, -moved.z)
	elif place > LAST + 0.5:
		# He looks back to see where you are.
		yaw = atan2(-(runner.x - body.position.x), -(runner.z - body.position.z))
	body.rotation.y = lerp_angle(body.rotation.y, yaw, 1.0 - exp(-10.0 * delta))
	var clip := RunnerAnimator.Clip.IDLE
	if flying:
		clip = RunnerAnimator.Clip.JUMP if moved.y > 0.0 else RunnerAnimator.Clip.FALL
	elif place < LOW.x and place > LOW.y:
		clip = RunnerAnimator.Clip.CROUCH
	elif speed > 0.6:
		clip = RunnerAnimator.Clip.RUN
	body.model.animate(clip, speed / PROFILE.size, 0.0, 0.0, delta)

func call_out(words: String, seconds := 2.6) -> void:
	body.call_out(words, seconds)
