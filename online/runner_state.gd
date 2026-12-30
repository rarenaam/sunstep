class_name RunnerState
extends RefCounted
## One moment of a runner, small enough to send many times per second.

const SIZE := 34
const FAR := 4000.0
const FAST := 90.0

## Milliseconds on the clock of whoever sent it.
var time := 0
var position := Vector3.ZERO
var velocity := Vector3.ZERO
var yaw := 0.0
var speed := 0.0
var clip := RunnerAnimator.Clip.IDLE
var fraction := 0.0
var wall_side := 0.0
var landings := 0
var impact := 0.0
var relocations := 0
## The mark in the neck: its phase, and how much Essence it holds.
var phase := 1
var essence := 0.0
## The weapon in Armory, whether it is in their hands, and whether they are
## down at The Center.
var weapon := 0
var drawn := false
var down := false

func encode() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(SIZE)
	bytes.encode_u32(0, time & 0xffffffff)
	for axis in 3:
		bytes.encode_float(4 + axis * 4, position[axis])
		bytes.encode_half(16 + axis * 2, velocity[axis])
	bytes.encode_half(22, wrapf(yaw, -PI, PI))
	bytes.encode_half(24, speed)
	bytes.encode_u8(26, clip)
	bytes.encode_u8(27, roundi(clampf(fraction, 0.0, 1.0) * 255.0))
	bytes.encode_s8(28, roundi(clampf(wall_side, -1.0, 1.0) * 127.0))
	bytes.encode_u8(29, landings & 0xff)
	bytes.encode_u8(30, clampi(roundi(impact * 8.0), 0, 255))
	bytes.encode_u8(31, relocations & 0xff)
	bytes.encode_u8(32, (phase & 7) << 5 | roundi(clampf(essence, 0.0, 1.0) * 31.0))
	bytes.encode_u8(33, weapon & 15 | int(drawn) << 4 | int(down) << 5)
	return bytes

## Returns null for anything a real runner could not have sent.
static func decode(bytes: PackedByteArray) -> RunnerState:
	if bytes.size() != SIZE:
		return null
	var state := RunnerState.new()
	state.time = bytes.decode_u32(0)
	for axis in 3:
		state.position[axis] = bytes.decode_float(4 + axis * 4)
		state.velocity[axis] = bytes.decode_half(16 + axis * 2)
	state.yaw = bytes.decode_half(22)
	state.speed = bytes.decode_half(24)
	if not state.position.is_finite() or not state.velocity.is_finite() or not is_finite(state.yaw) \
			or not is_finite(state.speed) or bytes.decode_u8(26) >= RunnerAnimator.Clip.size():
		return null
	if maxf(state.position.abs().x, maxf(state.position.abs().y, state.position.abs().z)) > FAR or state.velocity.length() > FAST or absf(state.speed) > FAST:
		return null
	state.clip = bytes.decode_u8(26) as RunnerAnimator.Clip
	state.fraction = bytes.decode_u8(27) / 255.0
	state.wall_side = bytes.decode_s8(28) / 127.0
	state.landings = bytes.decode_u8(29)
	state.impact = bytes.decode_u8(30) / 8.0
	state.relocations = bytes.decode_u8(31)
	state.phase = maxi(1, bytes.decode_u8(32) >> 5)
	state.essence = (bytes.decode_u8(32) & 31) / 31.0
	state.weapon = bytes.decode_u8(33) & 15
	state.drawn = bytes.decode_u8(33) >> 4 & 1 == 1
	state.down = bytes.decode_u8(33) >> 5 & 1 == 1
	return state
