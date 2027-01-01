class_name RunnerAnimator
extends Node3D

enum Clip { IDLE, WALK, RUN, SPRINT, JUMP, FALL, LAND, CROUCH, CROUCH_WALK, SLIDE,
	VAULT, MANTLE, WALL_RUN, WALL_JUMP, DOUBLE_JUMP, DASH, LAND_HARD, SOAR, SWIM }

const BONES := [
	"Pelvis", "Spine", "Chest", "Head",
	"UpperArm.L", "Forearm.L", "Hand.L", "UpperArm.R", "Forearm.R", "Hand.R",
	"Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R"
]
const GAITS := [Clip.WALK, Clip.RUN, Clip.SPRINT]
const THIGH := 0.365
const SHIN := 0.345

@export var outfit: PackedScene
## Another body on the same skeleton, from tools/make_folk.gd.
@export var look: Mesh
@export var idle_offset := 0.0
@export var pose_response := 15.0

var active_clip := Clip.IDLE
var model: Node3D
var skeleton: Skeleton3D
var _bones := PackedInt32Array()
var _angles: Array[Vector3] = []
var _root_offset := Vector3.ZERO
var _blended_root := Vector3.ZERO
var _time := 0.0
var _stride := 0.0
var footfalls := 0
var _pose_age := 0.0
var _last_clip := Clip.IDLE
var _landing_left := 0.0
var _landing_strength := 0.0
var _landing_duration := 0.25
var _hard_landing := false
var _lean := 0.0
var _bank := 0.0
## The right hand holds magic: ready to throw, from 0 to 1.
var armed := 0.0
var _armed := 0.0
var _cast_left := 0.0
var _cast_pitch := 0.0
## Arms open and head back, while magic streams in. From 0 to 1.
var offering := 0.0
## How far the upper body turns towards the aim, to the left in radians.
var twist := 0.0
var _twist := 0.0
## A back that is always a little bent, in radians.
var stoop := 0.0
## An arm that holds something does not swing along.
var carries_left := false
var carries_right := false
## Bent over a flower bed, from 0 to 1.
var tending := 0.0
## A weapon in the hands: how much the arms carry it, from 0 to 1.
var wielding := 0.0
var _wielding := 0.0
var _strike: StrikeClip
var _strike_time := 0.0
var _strike_pace := 1.0
var _strike_share := 0.0
## A swing out of a jump waits here until there is ground.
var _strike_stop := INF
var _swing: Array[Quaternion] = []
var _shares := PackedFloat32Array()
var _tending := 0.0
## Strokes through the water so far, and how much the body lies down in it.
var strokes := 0
var _stroke := 0.0
var _prone := 0.0

func _ready() -> void:
	if outfit == null:
		return
	model = outfit.instantiate()
	add_child(model)
	skeleton = _find_rig(model)
	if skeleton == null:
		push_error("Character outfit is missing its Skeleton3D.")
		return
	_show_vertex_colors()
	for bone_name in BONES:
		_bones.append(skeleton.find_bone(bone_name))
		_angles.append(Vector3.ZERO)
		_swing.append(Quaternion.IDENTITY)
		_shares.append(0.0)

func _show_vertex_colors() -> void:
	# The outfits store their colors per vertex. Godot 4.7 imports them with
	# vertex colors switched off, which renders every character white.
	for node in model.find_children("*", "MeshInstance3D", true, false):
		if look != null:
			(node as MeshInstance3D).mesh = look
		var mesh := (node as MeshInstance3D).mesh
		for surface in mesh.get_surface_count():
			var material := mesh.surface_get_material(surface) as BaseMaterial3D
			if material != null:
				material.vertex_color_use_as_albedo = true
		OutfitFinish.dress(node)

func mark_landing(impact: float, hard := false) -> void:
	_hard_landing = hard
	_landing_duration = 0.34 if hard else 0.25
	_landing_left = _landing_duration
	_landing_strength = clampf(impact / 10.0, 0.32, 1.28)

func clear_reaction() -> void:
	_landing_left = 0.0

const CAST_SECONDS := 0.42

## Throws with the right hand, up or down along the aim.
func cast(pitch: float) -> void:
	_cast_left = CAST_SECONDS
	_cast_pitch = clampf(pitch, -0.9, 0.9)

## Starts a swing. It follows on whatever swing was still busy.
func swing(clip: StrikeClip, pace := 1.0, from := 0.0, stop := INF) -> void:
	_strike = clip
	_strike_time = from
	_strike_pace = pace
	_strike_stop = stop

## Lets a swing that waits in the air go on.
func swing_on() -> void:
	_strike_stop = INF

func swinging() -> bool:
	return _strike != null

func drop_swing() -> void:
	_strike = null

## The part of a swing that can hurt somebody, for the light behind it.
func cutting() -> bool:
	return _strike != null and _strike_share > 0.3 and absf(_strike_time - _strike.accent + 0.03) < 0.16

## What the weapon wants from every bone, and how much of it. The legs keep
## running below a swing; somebody who stands still puts all of it in.
func _weapon_pose(speed: float, delta: float) -> void:
	_shares.fill(0.0)
	var climbing := active_clip in [Clip.VAULT, Clip.MANTLE, Clip.WALL_RUN, Clip.SOAR, Clip.SLIDE, Clip.SWIM]
	_wielding = move_toward(_wielding, 0.0 if climbing or offering > 0.0 else wielding, delta * 5.0)
	if _strike != null:
		_strike_time = minf(_strike_time + delta * _strike_pace, _strike_stop)
		if _strike_time >= _strike.seconds():
			_strike = null
	_strike_share = move_toward(_strike_share, 1.0 if _strike != null else 0.0, delta * (12.0 if _strike != null else 6.0))
	if _wielding <= 0.0 and _strike_share <= 0.0:
		return
	var grounded := active_clip in [Clip.IDLE, Clip.WALK, Clip.RUN, Clip.SPRINT, Clip.LAND, Clip.LAND_HARD]
	var still := (1.0 - smoothstep(0.5, 2.4, speed)) if grounded else 0.0
	if _strike != null:
		_read_swing(_strike, _strike_time, still, _strike_share)
	elif _wielding > 0.0:
		var calm := grounded and speed < 0.3
		var stance := Armory.clip("sword_idle" if calm else "combat_run")
		var time := fposmod(_time, stance.seconds()) if calm else _stride * stance.seconds()
		var share := _wielding * maxf(1.0 - _strike_share, 0.35)
		_read_swing(stance, time, 1.0 if calm else 0.0, share)
		if not calm:
			# Only the arms: the body leans as it always does.
			for i: int in [0, 1, 2, 3]:
				_shares[i] = 0.0
			if not grounded:
				for i: int in [4, 5, 6]:
					_shares[i] *= 0.35

func _read_swing(clip: StrikeClip, time: float, still: float, share: float) -> void:
	for i in _swing.size():
		_swing[i] = clip.rotation(i, time)
		_shares[i] = share
	# A body on running legs still turns from the hips up.
	_swing[1] = (Quaternion.IDENTITY.slerp(_swing[0], 1.0 - still) * _swing[1]).normalized()
	_shares[0] = share * still
	for i: int in [10, 11, 12, 13, 14, 15]:
		_shares[i] = share * still
	if absf(_twist) > 0.001:
		_swing[1] = Quaternion(Vector3.UP, _twist) * _swing[1]
	if still > 0.0:
		_root_offset = _root_offset.lerp(clip.lean(time), share * still)

## The bone in the skeleton that belongs to a place in BONES, or -1.
func bone(index: int) -> int:
	return _bones[index] if index < _bones.size() else -1

func hand_place() -> Vector3:
	var bone := _bones[9]
	return skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin if bone >= 0 else global_position + Vector3.UP * 1.2

## Whatever the legs do, the hand that throws goes its own way.
func _magic_arm(delta: float) -> float:
	_cast_left = maxf(0.0, _cast_left - delta)
	var climbing := active_clip in [Clip.VAULT, Clip.MANTLE, Clip.WALL_RUN, Clip.SWIM]
	_armed = move_toward(_armed, 0.0 if climbing else armed, delta * 5.0)
	_twist = lerpf(_twist, twist if _cast_left > 0.0 or _strike != null else 0.0, 1.0 - exp(-16.0 * delta))
	_angles[1].y += _twist * 0.45
	_angles[2].y += _twist * 0.55
	if offering > 0.0:
		_angles[4] = _angles[4].lerp(Vector3(0.35, 0.0, -0.85), offering)
		_angles[7] = _angles[7].lerp(Vector3(0.35, 0.0, 0.85), offering)
		_angles[5] = _angles[5].lerp(Vector3(0.45, 0.0, 0.0), offering)
		_angles[8] = _angles[8].lerp(Vector3(0.45, 0.0, 0.0), offering)
		_angles[2].x += 0.16 * offering
		_angles[3].x += 0.34 * offering
		for knee: int in [10, 13]:
			_angles[knee].x += 0.12 * offering
	if _cast_left > 0.0:
		var t := 1.0 - _cast_left / CAST_SECONDS
		var push := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.55, 1.0, t))
		_angles[7] = _angles[7].lerp(Vector3(1.62 + _cast_pitch - _angles[0].x - _angles[1].x - _angles[2].x, 0.0, 0.10), push)
		_angles[8] = _angles[8].lerp(Vector3(0.10, 0.0, 0.0), push)
		_angles[9] = Vector3(0.55 * push, 0.0, 0.0)
		_angles[4] = _angles[4].lerp(Vector3(-0.45, 0.0, -0.25), push * 0.8)
		_angles[5].x = lerpf(_angles[5].x, 0.9, push * 0.8)
		_angles[2].y += 0.28 * push
		return push
	if _armed > 0.0:
		var calm := _armed * (1.0 if active_clip in [Clip.IDLE, Clip.WALK, Clip.CROUCH] else 0.35)
		_angles[7] = _angles[7].lerp(Vector3(0.42 + 0.03 * sin(_time * 2.1), 0.0, 0.22), calm)
		_angles[8] = _angles[8].lerp(Vector3(1.25, 0.0, 0.0), calm)
	return 0.0

func animate(clip: Clip, speed: float, acceleration: float, turn: float, delta: float,
		fraction := 0.0, wall_side := 0.0) -> void:
	if skeleton == null:
		return
	_time += delta
	_landing_left = maxf(0.0, _landing_left - delta)
	active_clip = clip
	if clip in [Clip.IDLE, Clip.WALK, Clip.RUN, Clip.SPRINT] and _landing_left > 0.0:
		active_clip = Clip.LAND_HARD if _hard_landing else Clip.LAND

	var half := int(_stride * 2.0)
	_stride = fposmod(_stride + delta * _cadence(speed), 1.0)
	if int(_stride * 2.0) != half:
		footfalls += 1
	_root_offset = Vector3.ZERO
	_angles.fill(Vector3.ZERO)
	_lean = lerpf(_lean, clampf(acceleration * 0.009, -0.07, 0.12), 1.0 - exp(-7.0 * delta))
	_bank = lerpf(_bank, clampf(turn * 0.28, -0.22, 0.22), 1.0 - exp(-9.0 * delta))

	match active_clip:
		Clip.IDLE:
			_idle()
		Clip.WALK:
			_gait(speed, 0.12, 0.35, 0.09, false)
		Clip.RUN:
			_gait(speed, 0.22, 0.78, 0.20, false)
		Clip.SPRINT:
			_gait(speed, 0.36, 1.08, 0.29, false)
		Clip.JUMP, Clip.FALL:
			_air(active_clip == Clip.JUMP)
		Clip.LAND, Clip.LAND_HARD:
			_landing(speed)
		Clip.CROUCH, Clip.CROUCH_WALK:
			_gait(speed, 0.49, 0.28, 0.09, true)
		Clip.SLIDE:
			_slide()
		Clip.VAULT, Clip.MANTLE:
			_climb(fraction, active_clip == Clip.VAULT)
		Clip.WALL_RUN:
			_wall_stride(speed, wall_side)
		Clip.WALL_JUMP, Clip.DOUBLE_JUMP:
			_rebound(active_clip == Clip.WALL_JUMP)
		Clip.DASH:
			_dash(fraction)
		Clip.SOAR:
			_soar(fraction, wall_side)
		Clip.SWIM:
			_swim(speed, fraction, wall_side, delta)

	var push := _magic_arm(delta)
	if stoop > 0.0:
		_angles[1].x -= stoop * 0.5
		_angles[2].x -= stoop * 0.5
		_angles[3].x += stoop * 0.8
	_tending = move_toward(_tending, tending, delta * 1.6)
	if _tending > 0.0:
		var bow := smoothstep(0.0, 1.0, _tending)
		var busy := sin(_time * 2.6)
		_angles[0].x -= 0.24 * bow
		_angles[1].x -= 0.52 * bow
		_angles[2].x -= (0.42 + 0.03 * busy) * bow
		_angles[3].x += 0.28 * bow
		_angles[10].x += 0.24 * bow
		_angles[13].x += 0.24 * bow
		_angles[7] = _angles[7].lerp(Vector3(1.30 + 0.10 * busy, 0.0, 0.10), bow)
		_angles[8] = _angles[8].lerp(Vector3(0.35 + 0.22 * busy, 0.0, 0.0), bow)
	if carries_right:
		_angles[7] = Vector3(0.22 + 0.06 * sin(_stride * TAU), 0.0, 0.16)
		_angles[8] = Vector3(1.10, 0.0, 0.0)
	if carries_left:
		_angles[4] = Vector3(0.16 + 0.05 * sin(_stride * TAU), 0.0, -0.14)
		_angles[5] = Vector3(1.16, 0.0, 0.0)

	_weapon_pose(speed, delta)

	# Ease into a new pose, then follow the stride closely. A constant slow blend
	# shortens every step and makes the feet skate.
	if active_clip != _last_clip:
		if not (active_clip in GAITS and _last_clip in GAITS):
			_pose_age = 0.0
		_last_clip = active_clip
	_pose_age += delta
	var response := pose_response
	if active_clip in GAITS:
		response = lerpf(pose_response, 60.0, smoothstep(0.05, 0.28, _pose_age))
	elif active_clip == Clip.SWIM:
		response = lerpf(9.0, 24.0, smoothstep(0.05, 0.5, _pose_age))
	var blend := 1.0 - exp(-response * delta)
	if active_clip in [Clip.SLIDE, Clip.LAND, Clip.LAND_HARD, Clip.JUMP, Clip.VAULT,
			Clip.MANTLE, Clip.WALL_JUMP, Clip.DOUBLE_JUMP, Clip.DASH]:
		blend = 1.0 - exp(-maxf(pose_response, 23.0) * delta)
	_blended_root = _blended_root.lerp(_root_offset, blend if _strike == null else maxf(blend, 1.0 - exp(-24.0 * delta)))
	for index in _bones.size():
		var bone := _bones[index]
		if bone >= 0:
			var rotation := Quaternion.from_euler(_angles[index])
			if _shares[index] > 0.0:
				rotation = rotation.slerp(_swing[index], _shares[index])
			var pace := maxf(blend, 1.0 - exp(-45.0 * delta)) if push > 0.0 and index in [7, 8, 9] or _strike != null and _shares[index] > 0.0 else blend
			skeleton.set_bone_pose_rotation(bone, skeleton.get_bone_pose_rotation(bone).slerp(rotation, pace))
	var pelvis := _bones[0]
	if pelvis >= 0:
		skeleton.set_bone_pose_position(pelvis, skeleton.get_bone_rest(pelvis).origin + _blended_root)

func _idle() -> void:
	var breath := sin((_time + idle_offset) * 2.45)
	var weight_shift := sin((_time + idle_offset) * 1.07)
	_gait(0.0, 0.025, 0.0, 0.0, false)
	_root_offset.y = -0.011 + breath * 0.006
	_leg(0, 0.022, 0.13, 0.0)
	_leg(1, -0.014, 0.13, 0.0)
	_angles[1].z = weight_shift * 0.045
	_angles[2].x = breath * 0.027
	_angles[3] = Vector3(-0.02 + breath * 0.024, weight_shift * 0.12, -weight_shift * 0.036)
	_angles[5].x = 0.16 + breath * 0.06
	_angles[8].x = 0.19 - breath * 0.05

## Part of the stride a foot spends on the ground: long steps at a walk, short
## contacts with a floating phase at a sprint.
func _contact(speed: float) -> float:
	return lerpf(0.56, 0.34, clampf((speed - 1.0) / 6.0, 0.0, 1.0))

func _reach(speed: float) -> float:
	return minf(0.17 + speed * 0.055, 0.52)

## Strides per second that keep a planted foot close to the ground speed.
func _cadence(speed: float) -> float:
	var matching := speed * _contact(speed) / (2.0 * _reach(speed))
	return clampf(matching, 0.70, 1.35 + speed * 0.12)

func _gait(speed: float, lean: float, arm_swing: float, lift: float, crouched: bool, drop := 0.0) -> void:
	var moving := speed > 0.14
	var cycle := _stride * TAU
	var contact := _contact(speed)
	# The body is lowest over a planted foot and highest between two steps.
	var bounce := cos((_stride - contact * 0.5 - 0.25) * TAU * 2.0) if moving else 0.0
	_root_offset.y = -0.39 if crouched else -0.035 - minf(speed * 0.008, 0.07)
	_root_offset.y += bounce * (0.018 if crouched else minf(speed * 0.006, 0.042))
	_root_offset.y -= drop
	_angles[1] = Vector3(-lean * 0.72 - _lean, sin(cycle) * arm_swing * 0.12, _bank * 0.7)
	_angles[2] = Vector3(-lean * (1.10 if crouched else 0.52), -sin(cycle) * arm_swing * 0.10, _bank * 0.3)
	_angles[3] = Vector3(lean * 0.42, 0.0, -_bank * 0.70)

	var reach := _reach(speed)
	if crouched:
		reach = minf(reach, 0.29)
	for side in 2:
		var arm := 4 + side * 3
		var sway := sin(cycle + side * PI)
		var sign_side := -1.0 if side == 0 else 1.0
		_angles[arm] = Vector3(-sway * arm_swing + (0.20 if crouched else 0.0), 0.0, sign_side * 0.09)
		_angles[arm + 1].x = (0.20 + arm_swing * 0.62) + arm_swing * (1.0 - sway) * 0.28

		var ankle_forward := 0.18 if crouched else 0.015
		var ankle_rise := 0.0
		if moving:
			var phase := fposmod(_stride + side * 0.5, 1.0)
			if phase < contact:
				ankle_forward += lerpf(reach, -reach, phase / contact)
			else:
				var swing := (phase - contact) / (1.0 - contact)
				ankle_forward += lerpf(-reach, reach, smoothstep(0.0, 1.0, swing))
				ankle_rise = sin(swing * PI) * lift
		_leg(side, ankle_forward, 0.13 + ankle_rise, 0.0)

func _air(rising: bool) -> void:
	_root_offset.y = -0.085 if rising else -0.04
	_angles[1].x = -0.27 if rising else -0.08
	_angles[2].x = -0.13 if rising else 0.10
	_angles[3].x = 0.07
	_angles[4] = Vector3(0.57 if rising else 0.16, 0.0, -0.33 if rising else -0.60)
	_angles[7] = Vector3(-0.42 if rising else 0.28, 0.0, 0.32 if rising else 0.64)
	_angles[5].x = 0.79 if rising else 0.31
	_angles[8].x = 0.70 if rising else 0.42
	_leg(0, 0.41 if rising else 0.19, 0.44 if rising else 0.26, -0.18)
	_leg(1, -0.17 if rising else -0.05, 0.30 if rising else 0.16, 0.12)

func _landing(speed: float) -> void:
	var compression := sin(clampf(_landing_left / _landing_duration, 0.0, 1.0) * PI) * _landing_strength
	# A moving runner absorbs the landing in stride. Only a standing one plants
	# both feet.
	var running := clampf(speed / 6.0, 0.0, 1.0)
	_gait(speed, 0.18, lerpf(0.44, 0.82, running), lerpf(0.11, 0.18, running), false, 0.22 * compression)
	_angles[1].x -= 0.27 * compression
	_angles[2].x -= 0.18 * compression
	if _hard_landing:
		_angles[4].x += compression * 0.43
		_angles[7].x += compression * 0.31
	if speed < 1.6:
		_leg(0, 0.16, 0.13, 0.0)
		_leg(1, -0.17, 0.13, 0.0)

func _slide() -> void:
	_root_offset.y = -0.59
	_angles[1].x = 0.91
	_angles[2].x = 0.42
	_angles[3].x = -0.97
	_angles[1].z = _bank * 0.38 + sin(_time * 9.0) * 0.026
	_angles[4] = Vector3(-0.52, 0.0, -0.62)
	_angles[7] = Vector3(-0.61, 0.0, 0.49)
	_angles[5].x = 0.20
	_angles[8].x = 0.35
	_leg(0, 0.65, 0.13, 0.04)
	_leg(1, 0.46, 0.15, 0.18)

func _climb(fraction: float, vault: bool) -> void:
	var lift := sin(fraction * PI)
	var reach := 1.0 - smoothstep(0.52, 1.0, fraction)
	_root_offset = Vector3(0, -0.08 - lift * 0.27, 0.0)
	_angles[1].x = -(0.44 if vault else 0.25) * reach
	_angles[2] = Vector3(-0.15 * lift, 0.16 * lift if vault else 0.0, 0.0)
	_angles[3].x = 0.2 * reach
	_angles[4] = Vector3((1.22 if vault else 1.74) * reach, 0.0, -0.17)
	_angles[7] = Vector3((0.52 if vault else 1.63) * reach, 0.0, 0.22)
	_angles[5].x = 0.21 + 0.80 * lift
	_angles[8].x = 0.24 + 0.76 * lift
	_leg(0, 0.13 + lift * 0.39, 0.13 + lift * 0.24, -0.09)
	_leg(1, -0.18 + lift * 0.38, 0.13 + lift * 0.37, 0.04)

func _wall_stride(speed: float, side: float) -> void:
	_gait(speed, 0.29, 0.87, 0.24, false)
	_angles[1].z += side * 0.25
	_angles[2].z += side * 0.12
	_angles[3].z -= side * 0.18
	var contact_arm := 7 if side > 0.0 else 4
	_angles[contact_arm].z = side * 0.89
	_angles[contact_arm].x *= 0.42

func _rebound(wall: bool) -> void:
	_air(true)
	_root_offset.y = -0.15
	_angles[2].y = 0.31 if wall else -0.08
	_angles[4].x = 1.03 if wall else 0.31
	_angles[7].x = -0.42 if wall else 0.87
	_leg(0, 0.40, 0.49, -0.09)
	_leg(1, -0.28 if wall else 0.24, 0.34, 0.06)

func _dash(fraction: float) -> void:
	var extension := sin(fraction * PI)
	_root_offset.y = -0.16
	_angles[1].x = -0.51 - 0.25 * extension
	_angles[2].x = -0.19
	_angles[3].x = 0.23
	_angles[4] = Vector3(-0.29, 0.0, -0.18)
	_angles[7] = Vector3(0.56, 0.0, 0.15)
	_angles[5].x = 0.79
	_angles[8].x = 1.03
	_leg(0, 0.37, 0.23 + extension * 0.14, 0.0)
	_leg(1, -0.45, 0.19, 0.15)

## Weightless: upright while it hovers, stretched out along the way it flies.
func _soar(prone: float, climb: float) -> void:
	prone = smoothstep(0.12, 0.85, prone)
	var calm := 1.0 - prone
	var breath := sin(_time * 1.9)
	_root_offset.y = 0.035 * breath * calm - 0.02
	_angles[0] = Vector3(-(1.20 - climb * 1.05) * prone - 0.08 * calm, 0.0, _bank * 1.5 * prone)
	_angles[1].x = 0.10 * prone + 0.03 * breath * calm
	_angles[2].x = 0.16 * prone + 0.08 * calm
	_angles[3].x = 0.72 * prone * (1.0 - 0.6 * absf(climb)) + 0.06 * calm
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		var arm := 4 + side * 3
		var flutter := sin(_time * 5.3 + side * 2.1) * 0.035 * prone
		_angles[arm] = Vector3(lerpf(0.10, -0.32, prone) + flutter, 0.0, out * lerpf(0.40 + 0.04 * breath, 0.34, prone))
		_angles[arm + 1].x = lerpf(0.42, 0.10, prone)
		var leg := 10 + side * 3
		_angles[leg] = Vector3(lerpf(0.30 if side == 0 else 0.02, 0.05 - 0.16 * side, prone) + flutter, 0.0, out * 0.05)
		_angles[leg + 1].x = lerpf(-0.72 if side == 0 else -0.24, -0.10 - 0.30 * side, prone) - absf(flutter)
		_angles[leg + 2].x = -0.55

## Treads water, crawls along the surface, or glides below it with long strokes.
## `deep` is 0 at the surface and 1 for a diver, `climb` how steeply they go up.
func _swim(speed: float, deep: float, climb: float, delta: float) -> void:
	_prone = lerpf(_prone, maxf(smoothstep(0.5, 2.0, speed), deep * 0.55), 1.0 - exp(-5.0 * delta))
	var last := int(_stroke * 2.0)
	_stroke = fposmod(_stroke + delta * lerpf(0.55, 0.30 + speed * 0.14, _prone), 1.0)
	if int(_stroke * 2.0) != last and speed > 0.9:
		strokes += 1
	var turn := _stroke * TAU
	var upright := 1.0 - _prone
	var bob := sin(_time * 1.9)
	# The hips hang low in somebody who floats and lie at the surface in a crawl.
	_root_offset.y = lerpf(lerpf(0.02 * bob, 0.44 + 0.015 * bob, _prone), lerpf(-0.14, -0.43, _prone), deep)
	var lie := 1.42 - climb * lerpf(0.25, 1.15, deep)
	var roll := sin(turn) * 0.30 * _prone * (1.0 - deep)
	_angles[0] = Vector3(-lie * _prone - 0.06 * upright, roll, _bank * 1.2 * _prone)
	_angles[1] = Vector3(0.12 * _prone - 0.10 * upright, roll * 0.5, 0.0)
	_angles[2].x = 0.14 * _prone
	_angles[3] = Vector3(lerpf(0.10, 0.74 - 0.30 * deep, _prone), -roll * 1.3, 0.0)
	for side in 2:
		var out := -1.0 if side == 0 else 1.0
		var arm := 4 + side * 3
		var half := turn + side * PI
		# One arm after the other goes forward over the water and back below it.
		var over := smoothstep(0.35, 1.0, -sin(half))
		var crawl := Vector3(PI - half, 0.0, out * (0.10 + 0.25 * over))
		var crawl_bend := 0.18 + 0.95 * over + 0.45 * maxf(0.0, sin(half))
		# Both arms reach out, sweep to the sides and come back along the chest.
		var sweep := smoothstep(0.0, 0.42, _stroke) * (1.0 - smoothstep(0.58, 0.92, _stroke))
		var fold := smoothstep(0.42, 0.62, _stroke) * (1.0 - smoothstep(0.74, 0.96, _stroke))
		var glide := Vector3(lerpf(2.85, 1.25, sweep), 0.0, out * (0.10 + 1.05 * sweep * (1.0 - fold)))
		var glide_bend := 0.12 + 1.75 * fold
		var tread := Vector3(0.55 + 0.16 * sin(_time * 3.1 + side * 1.4), 0.0, out * (0.78 + 0.24 * sin(_time * 3.1 + side * PI)))
		var pull := _turned(crawl).slerp(_turned(glide), deep)
		_angles[arm] = _turned(tread).slerp(pull, _prone).get_euler()
		_angles[arm + 1].x = lerpf(0.55 + 0.2 * sin(_time * 3.1), lerpf(crawl_bend, glide_bend, deep), _prone)
		var leg := 10 + side * 3
		var kick := sin(turn * 3.0 + side * PI)
		var pedal := _time * 3.4 + side * PI
		_angles[leg] = Vector3(lerpf(0.42 + 0.34 * sin(pedal), 0.02 + 0.24 * kick, _prone), 0.0, out * lerpf(0.13, 0.04, _prone))
		_angles[leg + 1].x = lerpf(-0.72 - 0.34 * cos(pedal), -0.16 - 0.18 * maxf(0.0, -kick), _prone)
		_angles[leg + 2].x = lerpf(-0.25, -0.75, _prone)

static func _turned(angles: Vector3) -> Quaternion:
	return Quaternion.from_euler(angles)

func _leg(side: int, forward: float, ankle_height: float, toe: float) -> void:
	var hip := 10 + side * 3
	var down := maxf(0.035, 0.84 + _root_offset.y - ankle_height)
	var span := clampf(Vector2(forward, down).length(), 0.09, THIGH + SHIN - 0.004)
	var femur := acos(clampf((THIGH * THIGH + span * span - SHIN * SHIN) / (2.0 * THIGH * span), -1.0, 1.0))
	var knee := acos(clampf((THIGH * THIGH + SHIN * SHIN - span * span) / (2.0 * THIGH * SHIN), -1.0, 1.0)) - PI
	var thigh := atan2(forward, down) + femur
	_angles[hip].x = thigh
	_angles[hip + 1].x = knee
	_angles[hip + 2].x = -thigh - knee + toe

func _find_rig(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node
	for child in node.get_children():
		var found := _find_rig(child)
		if found != null:
			return found
	return null
