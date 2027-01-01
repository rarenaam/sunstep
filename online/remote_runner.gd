class_name RemoteRunner
extends Node3D
## Somebody else's runner. It plays back what their game reported a fraction of
## a second ago, so an uneven connection still looks like an even run.

const OUTFIT := preload("res://assets/characters/runner.glb")
const HISTORY := 90
const MIN_DELAY := 65.0
const MAX_DELAY := 450.0
const COAST := 0.12
## Somebody who is suddenly this far away went through a rift.
const FAR_AWAY := 40.0
## Moves that light up the mark.
const FLARES := [RunnerAnimator.Clip.DASH, RunnerAnimator.Clip.DOUBLE_JUMP, RunnerAnimator.Clip.WALL_JUMP]

var title := "Runner":
	set(value):
		title = value
		_label_distance = -1
var slot := 0:
	set(value):
		slot = value
		# The tone mapping dims flat colors a little.
		badge.modulate = RunnerColors.label(slot) * Color(1.35, 1.35, 1.35)
		if visual.is_node_ready():
			RunnerColors.dress(visual, slot)

var visual := RunnerAnimator.new()
var mark: AstralMark
var astral: AstralBody
var wake: WaterWake
var blade: HeldBlade
var badge := Label3D.new()
var delay := 120.0
## You are in a place of your own, where nobody else shows up.
var elsewhere := false
var _samples: Array[RunnerState] = []
var _lateness := PackedFloat32Array()
var _quickest := 0.0
var _play := -INF
var _shown: RunnerState
var _yaw := 0.0
var _speed := 0.0
var _label_distance := -1

func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	visual.outfit = OUTFIT
	badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	badge.fixed_size = true
	badge.no_depth_test = true
	badge.pixel_size = 0.00115
	badge.font_size = 30
	badge.outline_size = 9
	badge.outline_modulate = Color(0.035, 0.10, 0.09, 0.85)
	badge.position.y = 2.12

func _ready() -> void:
	add_child(visual)
	add_child(badge)
	mark = AstralMark.wear(visual)
	astral = AstralBody.wear(visual)
	wake = WaterWake.wear(self)
	blade = HeldBlade.wear(visual)
	RunnerColors.dress(visual, slot)
	hide()

## Throws something magical. The hand turns with the body.
func cast(way: Vector3) -> void:
	visual.twist = clampf(angle_difference(visual.rotation.y, atan2(-way.x, -way.z)), -1.25, 1.25)
	visual.cast(asin(clampf(way.normalized().y, -1.0, 1.0)))
	mark.flare(0.7)

## Swings whatever they hold.
func swing(move: int, pace: float, from: float, stop: float) -> void:
	if move < Armory.moves().size():
		visual.swing(Armory.clip(Armory.moves()[move]), pace, from, stop)

func is_down() -> bool:
	return _shown != null and _shown.down

## Takes a report that arrived at the given time on this computer's clock.
func receive(state: RunnerState, now: float) -> void:
	if not _samples.is_empty() and state.time <= _samples[-1].time:
		return
	_samples.append(state)
	if _samples.size() > HISTORY:
		_samples.pop_front()
	_lateness.append(now - state.time)
	if _lateness.size() > HISTORY:
		_lateness.remove_at(0)
	# The quickest recent report tells the distance, the slow ones how much
	# reserve it takes to never run dry.
	var sorted := _lateness.duplicate()
	sorted.sort()
	_quickest = sorted[0]
	var slowest := sorted[int((sorted.size() - 1) * 0.96)] - _quickest
	delay = clampf(1000.0 / NetSession.RATE + slowest + 12.0, MIN_DELAY, MAX_DELAY)

func _process(delta: float) -> void:
	advance(delta, Time.get_ticks_msec())

func advance(delta: float, now: float) -> void:
	if _samples.is_empty():
		return
	var wanted := now - _quickest - delay
	_play += delta * 1000.0
	var drift := wanted - _play
	if absf(drift) > 700.0:
		_play = wanted
	else:
		# Catch up or slow down by at most a tenth. Nobody notices that.
		_play += clampf(drift * 0.12, -100.0, 100.0) * delta
	while _samples.size() > 2 and _samples[1].time <= _play:
		_samples.pop_front()

	var from := _samples[0]
	var to := _samples[1] if _samples.size() > 1 else from
	if to.time <= _play:
		from = to
	var span := (to.time - from.time) / 1000.0
	var heading := from.yaw
	var speed := from.speed
	if to == from or to.relocations != from.relocations:
		var coast := clampf((_play - from.time) / 1000.0, 0.0, COAST if to == from else 0.0)
		position = from.position + from.velocity * Vector3(1, 0, 1) * coast
	else:
		var weight := clampf((_play - from.time) / (to.time - from.time), 0.0, 1.0)
		position = _curve(from, to, span, weight)
		heading = lerp_angle(from.yaw, to.yaw, weight)
		speed = lerpf(from.speed, to.speed, weight)
	_show_moment(from, heading, speed, delta)

## Follows the reported speeds between two positions. Moves that jump about,
## such as a climb, fall back to a straight line.
func _curve(from: RunnerState, to: RunnerState, span: float, weight: float) -> Vector3:
	var average := (to.position - from.position) / span
	var leave := from.velocity if from.velocity.distance_to(average) < 4.5 else average
	var arrive := to.velocity if to.velocity.distance_to(average) < 4.5 else average
	var t2 := weight * weight
	var t3 := t2 * weight
	return from.position * (2.0 * t3 - 3.0 * t2 + 1.0) + leave * span * (t3 - 2.0 * t2 + weight) \
		+ to.position * (3.0 * t2 - 2.0 * t3) + arrive * span * (t3 - t2)

func _show_moment(state: RunnerState, heading: float, speed: float, delta: float) -> void:
	var clip := state.clip
	if _shown != null and state.relocations == _shown.relocations and state.landings != _shown.landings:
		visual.mark_landing(state.impact, state.impact >= NetSession.HARD_LANDING)
		ArcaneMoves.landing(global_position, state.impact)
	if clip in [RunnerAnimator.Clip.JUMP, RunnerAnimator.Clip.DOUBLE_JUMP, RunnerAnimator.Clip.WALL_JUMP]:
		visual.clear_reaction()
	if clip in FLARES and (_shown == null or clip != _shown.clip):
		mark.flare()
		_show_move(clip, state.velocity)
	# Whoever sinks slowly in the middle of a jump is carried by the mark.
	mark.drawing = clip in [RunnerAnimator.Clip.WALL_RUN, RunnerAnimator.Clip.SOAR] or clip == RunnerAnimator.Clip.JUMP and state.velocity.y < -0.1
	mark.grow(state.phase, state.essence, _shown != null)
	if _play - state.time > 1500.0:
		# Nothing heard for a while: stand still instead of running on the spot.
		clip = RunnerAnimator.Clip.IDLE
		speed = 0.0
	blade.take(Armory.at(state.weapon))
	blade.draw(state.drawn)
	visual.wielding = 1.0 if state.drawn else 0.0
	# Nobody else can fly, so the pose says enough.
	astral.turn(clip == RunnerAnimator.Clip.SOAR)
	var turn := 0.0
	var pull := 0.0
	if _shown != null and state.relocations == _shown.relocations:
		turn = angle_difference(_yaw, heading) / maxf(delta, 0.001) / 12.0
		pull = (speed - _speed) / maxf(delta, 0.001)
	elif _shown != null and state.position.distance_to(_shown.position) > FAR_AWAY:
		ArcaneShow.play("rift_departure", _shown.position, 0.95, visual.global_basis.x, "mark")
		ArcaneShow.play("rift_arrival", state.position, 0.95, visual.global_basis.x, "mark")
	_shown = state
	_yaw = heading
	_speed = speed
	visual.rotation.y = heading
	visual.animate(clip, speed, pull, turn, delta, state.fraction, state.wall_side)
	visible = not elsewhere
	if visible:
		wake.feel(global_position, state.velocity, clip == RunnerAnimator.Clip.SWIM, visual.strokes, delta)
	_write_label()

## The wind of a move, and of somebody who goes or comes through a rift.
func _show_move(clip: RunnerAnimator.Clip, speed: Vector3) -> void:
	if _shown == null:
		return
	if clip == RunnerAnimator.Clip.DASH:
		ArcaneMoves.dash(global_position, speed if speed.length() > 1.0 else -visual.global_basis.z)
	else:
		ArcaneMoves.air_jump(global_position)

func _write_label() -> void:
	var view := get_viewport().get_camera_3d() if is_inside_tree() else null
	if view == null:
		return
	var distance := roundi(view.global_position.distance_to(global_position))
	if distance == _label_distance:
		return
	_label_distance = distance
	badge.text = title if distance < 35 else "%s  ·  %d m" % [title, distance]
