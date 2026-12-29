class_name LooseStone
extends AnimatableBody3D
## A stone of the Drift that does not stay where it is: one that swings back
## and forth and carries whoever stands on it, or one that falls soon after
## somebody lands on it and comes back a little later.

const GONE_FOR := 3.4
const DROP := 19.0

enum State { HOLDING, SHAKING, FALLING, GONE }

var state := State.HOLDING
var size := Vector3.ONE
## Half of the way it swings, in its own space. Zero for a stone that falls.
var swing := Vector3.ZERO
var period := 5.0
var phase := 0.0
var patience := 1.0
var home := Vector3.ZERO
## What shows. It shakes without the ground under a runner doing the same.
var skin := Node3D.new()
var _left := 0.0
var _speed := 0.0
var _way := Vector3.ZERO
var _box := CollisionShape3D.new()

func _init(piece: Dictionary) -> void:
	collision_layer = 1
	collision_mask = 0
	sync_to_physics = false
	size = piece.size
	position = (piece.at as Vector3) + Vector3.DOWN * size.y * 0.5
	rotation.y = piece.yaw + piece.get("turn", 0.0)
	home = position
	swing = piece.get("swing", Vector3.ZERO)
	period = piece.get("period", 5.0)
	phase = piece.get("phase", 0.0)
	patience = piece.get("patience", 1.0)
	_way = Basis(Vector3.UP, rotation.y) * swing
	var shape := BoxShape3D.new()
	shape.size = size
	_box.shape = shape
	add_child(_box)
	skin.name = "Skin"
	add_child(skin)

func swings() -> bool:
	return swing != Vector3.ZERO

## Where it is at this moment of the mission. The same in every game.
func place_at(clock: float) -> Vector3:
	return home + _way * sin((clock / period + phase) * TAU)

func move(clock: float, delta: float, somebody: bool) -> void:
	if swings():
		position = place_at(clock)
		return
	match state:
		State.HOLDING:
			if somebody:
				state = State.SHAKING
				_left = patience
		State.SHAKING:
			_left -= delta
			skin.position = Vector3(sin(_left * 71.0), 0.4 * sin(_left * 53.0), cos(_left * 62.0)) * 0.022
			skin.rotation.z = sin(_left * 47.0) * 0.012
			if _left <= 0.0:
				state = State.FALLING
				_left = GONE_FOR
				_speed = 1.5
		State.FALLING:
			_left -= delta
			_speed += DROP * delta
			position.y -= _speed * delta
			skin.rotation.x += delta * 0.7
			if position.y < home.y - 1.0:
				_box.disabled = true
			if position.y < home.y - 26.0:
				skin.visible = false
				state = State.GONE
		State.GONE:
			_left -= delta
			if _left <= 0.0:
				_come_back()

func _come_back() -> void:
	state = State.HOLDING
	position = home
	_box.disabled = false
	skin.position = Vector3.ZERO
	skin.rotation = Vector3.ZERO
	skin.visible = true
	skin.scale = Vector3.ONE * 0.05
	reset_physics_interpolation()
	create_tween().tween_property(skin, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Whether these feet stand on it.
func carries(feet: Vector3) -> bool:
	var at := (feet - global_position) * global_basis
	return absf(at.x) < size.x * 0.5 + 0.34 and absf(at.z) < size.z * 0.5 + 0.34 and absf(at.y - size.y * 0.5) < 0.22
