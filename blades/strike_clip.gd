class_name StrikeClip
extends Resource
## One swing for a runner, baked by tools/bake_strikes.gd from the Dawn library:
## a rotation for each of the 16 bones in RunnerAnimator.BONES, frame after
## frame, and where the hips are.

const BONES := 16

@export var fps := 30.0
@export var frames := 0
## The moment it hits, and from when the next swing may follow, in seconds.
@export var accent := 0.4
@export var link := 0.5
@export var poses := PackedFloat32Array()
@export var hips := PackedVector3Array()

func seconds() -> float:
	return (frames - 1) / fps

func rotation(bone: int, time: float) -> Quaternion:
	var spot := clampf(time * fps, 0.0, frames - 1.0)
	var first := int(spot)
	return _at(bone, first).slerp(_at(bone, mini(first + 1, frames - 1)), spot - first)

func lean(time: float) -> Vector3:
	var spot := clampf(time * fps, 0.0, frames - 1.0)
	var first := int(spot)
	return hips[first].lerp(hips[mini(first + 1, frames - 1)], spot - first)

func _at(bone: int, frame: int) -> Quaternion:
	var i := (frame * BONES + bone) * 4
	return Quaternion(poses[i], poses[i + 1], poses[i + 2], poses[i + 3])
