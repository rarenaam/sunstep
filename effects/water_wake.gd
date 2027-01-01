class_name WaterWake
extends Node3D
## What somebody does to the water, the same for your own runner and for a
## friend's: a splash when they fall in, steps through the shallows, waves with
## every stroke, bubbles below and drops when they come out.

const SOUNDS := {
	"step": preload("res://assets/audio/water_step.wav"),
	"small": preload("res://assets/audio/splash_small.wav"),
	"big": preload("res://assets/audio/splash_big.wav"),
	"stroke": preload("res://assets/audio/swim_stroke.wav"),
	"out": preload("res://assets/audio/water_out.wav"),
	"bubbles": preload("res://assets/audio/water_bubbles.wav")
}
## One step through the shallows, in meters.
const STEP := 0.95
const DRIPPING := 1.7

var depth := 0.0
var _entry := AudioStreamPlayer3D.new()
var _steps := AudioStreamPlayer3D.new()
var _drips := CPUParticles3D.new()
var _bubbles := CPUParticles3D.new()
var _fall := 0.0
var _gone := 0.0
var _strokes := 0
var _wait := 0.0
var _breath := 0.0
var _wet := 0.0
var _soaked := 0.0
var _last := Vector3.INF

static func wear(body: Node3D) -> WaterWake:
	var wake := WaterWake.new()
	wake.name = "WaterWake"
	body.add_child(wake)
	return wake

func _ready() -> void:
	for player: AudioStreamPlayer3D in [_entry, _steps]:
		player.bus = &"Effects"
		player.unit_size = 4.0
		player.max_distance = 26.0
		add_child(player)
	_drips.mesh = Splash.drop_mesh()
	_drips.amount = 14
	_drips.lifetime = 0.6
	_drips.emission_box_extents = Vector3(0.20, 0.45, 0.16)
	_drips.gravity = Vector3(0.0, -9.8, 0.0)
	_drips.scale_amount_min = 0.014
	_drips.scale_amount_max = 0.030
	_bubbles.mesh = Splash.drop_mesh()
	_bubbles.amount = 9
	_bubbles.lifetime = 1.1
	_bubbles.emission_box_extents = Vector3(0.10, 0.06, 0.10)
	_bubbles.gravity = Vector3(0.0, 1.6, 0.0)
	_bubbles.initial_velocity_min = 0.1
	_bubbles.initial_velocity_max = 0.4
	_bubbles.scale_amount_min = 0.02
	_bubbles.scale_amount_max = 0.055
	_bubbles.one_shot = true
	_bubbles.explosiveness = 0.5
	for part: CPUParticles3D in [_drips, _bubbles]:
		part.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		part.emitting = false
		part.local_coords = false
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	_drips.position.y = 1.0

## Once per moment. `strokes` counts the strokes of the animation so far.
func feel(at: Vector3, velocity: Vector3, swimming: bool, strokes: int, delta: float) -> void:
	var before := depth
	depth = WaterMap.depth(at)
	var moved := 0.0 if _last == Vector3.INF or _last.distance_to(at) > 3.0 else Vector2(at.x - _last.x, at.z - _last.z).length()
	var jumped_here := _last != Vector3.INF and _last.distance_to(at) > 3.0
	_last = at
	_wait = maxf(0.0, _wait - delta)
	# Landing stops a fall before it is told, so remember it for a moment.
	_fall = maxf(-velocity.y, _fall - 70.0 * delta)
	_soaked = maxf(0.0, _soaked - delta)
	_drips.emitting = depth <= 0.35 and _soaked > 0.0
	if depth <= 0.0:
		if before > 0.35 and not jumped_here:
			_soaked = DRIPPING * clampf(_wet, 0.3, 1.0)
			if velocity.y > 2.0:
				_say(_entry, "out", -9.0)
				Splash.play(Vector3(at.x, at.y + 0.05, at.z), 0.22)
		_wet = 0.0
		return
	_wet = maxf(_wet, depth / 1.3)
	var top := Vector3(at.x, at.y + depth, at.z)
	if before <= 0.0 and not jumped_here:
		_fall_in(top)
	if swimming and depth > 2.0:
		_dive(at, delta)
		return
	_gone += moved
	if swimming:
		if strokes != _strokes:
			_strokes = strokes
			var ahead := Vector3(velocity.x, 0.0, velocity.z).limit_length(1.0)
			var side := ahead.cross(Vector3.UP) * (0.34 if strokes % 2 == 0 else -0.34)
			WaterRings.add(top + ahead * 0.5 + side, 0.55)
			Splash.play(top + ahead * 0.75 + side, 0.10)
			_say(_steps, "stroke", -13.0)
		elif _wait <= 0.0:
			_wait = 1.1
			WaterRings.add(top, 0.22)
	elif _gone > STEP and moved > 0.0:
		_gone = 0.0
		var pace := Vector2(velocity.x, velocity.z).length()
		var power := clampf(pace / 9.0, 0.15, 1.0)
		WaterRings.add(top, 0.35 + 0.35 * power)
		if depth < 1.2:
			Splash.play(top, 0.05 + 0.20 * power, velocity * 0.08)
		_say(_steps, "step", lerpf(-16.0, -8.0, power))

func _fall_in(top: Vector3) -> void:
	var force := clampf((_fall - 1.0) / 11.0, 0.0, 1.0)
	if force <= 0.02:
		return
	WaterRings.add(top, 0.5 + force)
	Splash.play(top, force)
	_say(_entry, "big" if force > 0.45 else "small", lerpf(-12.0, -3.0, force))

func _dive(at: Vector3, delta: float) -> void:
	_breath -= delta
	if _breath > 0.0:
		return
	_breath = randf_range(1.0, 1.9)
	_bubbles.global_position = at + Vector3.UP * 0.55
	_bubbles.restart()
	_say(_steps, "bubbles", -15.0)

func _say(player: AudioStreamPlayer3D, sound: String, volume: float) -> void:
	player.stream = SOUNDS[sound]
	player.volume_db = volume
	player.pitch_scale = randf_range(0.90, 1.12)
	player.play()
