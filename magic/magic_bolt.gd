class_name MagicBolt
extends Node3D
## Something magical that flies. MagicCaster keeps a small pool of them for
## every ability and moves them; a scene only decides what one looks like.

signal spent(bolt: MagicBolt)

var ability: MagicAbility
var flying := false
var heading := Vector3.FORWARD
## Of somebody else: it looks the same, but hits nothing here.
var borrowed := false
var travelled := 0.0

func launch(from: Vector3, way: Vector3) -> void:
	global_position = from
	heading = way.normalized()
	travelled = 0.0
	flying = true
	show()
	_begin()

## One step further. Returns the place it came from.
func fly(delta: float) -> Vector3:
	var before := global_position
	var step := ability.speed * delta
	global_position += heading * step
	travelled += step
	return before

## The end: against something, or just out of breath.
func finish(at: Vector3, struck: bool) -> void:
	global_position = at
	flying = false
	_end(struck)
	spent.emit(self)

func _begin() -> void:
	pass

func _end(_struck: bool) -> void:
	hide()
