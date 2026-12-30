extends RefCounted
## Runs through the last evening from slab to slab, without any abilities. The
## tests use it to see that everybody can get to the gate in time.

const EDGE := 0.30
## Something to jump over, to slide below, and where.
const HURDLES := [-38.2, -122.4, -130.8]
const BEAM := -46.2
const LANE := 0.9

var runner: SunskipRunner
var falls: Array[String] = []
var _since := 0
var _still := 0

func plot(who: SunskipRunner) -> void:
	runner = who

func recover() -> void:
	falls.append("%.0f" % NightLayout.local(runner.global_position).z)
	_since = 0

func command() -> MoveCommand:
	var order := MoveCommand.new()
	var feet := runner.global_position
	var at := NightLayout.local(feet)
	_since += 1
	order.sprint = true
	var stand := runner.is_on_floor()
	if stand and _since > 6:
		_since = 7
	order.direction = Vector3(clampf((_lane(at.z) - at.x) * 0.8, -0.6, 0.6), 0.0, -1.0).normalized()
	if not stand:
		order.holding_jump = runner.velocity.y > 0.0
		return order
	_still = _still + 1 if runner.ground_speed < 0.5 else 0
	var low := runner.stance.kind != RunnerStance.Kind.STAND
	if at.z > BEAM - 1.6 and at.z < BEAM + 2.8:
		order.slide = at.z > BEAM and runner.mode != RunnerMotor.Mode.SLIDE and runner.ground_speed > 3.0
		order.holding_slide = true
		order.toggle_crouch = _still > 12 and not low
		return order
	if low and runner.stance.kind == RunnerStance.Kind.CROUCH and _since > 6:
		order.toggle_crouch = true
		_since = 0
		return order
	if _since < 6:
		return order
	for hurdle: float in HURDLES:
		if at.z > hurdle and at.z < hurdle + 2.1:
			return _jump(order)
	if not _ground(feet + Vector3.FORWARD * EDGE) or _wall(feet) or _still > 14:
		return _jump(order)
	return order

func _jump(order: MoveCommand) -> MoveCommand:
	order.jump = true
	order.holding_jump = true
	_since = 0
	_still = 0
	return order

## Around the well and over the bridge, the way the boy goes.
func _lane(z: float) -> float:
	for i in range(1, MemoryBoy.LANE.size()):
		if z >= MemoryBoy.LANE[i].y:
			return lerpf(MemoryBoy.LANE[i - 1].x, MemoryBoy.LANE[i].x, clampf(inverse_lerp(MemoryBoy.LANE[i - 1].y, MemoryBoy.LANE[i].y, z), 0.0, 1.0))
	return LANE

func _ground(at: Vector3) -> bool:
	return _hits(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.7)

## A ledge right in front.
func _wall(feet: Vector3) -> bool:
	return _hits(feet + Vector3.UP * 0.55, feet + Vector3.UP * 0.55 + Vector3.FORWARD * 1.5)

func _hits(from: Vector3, to: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, runner.collision_mask)
	ray.exclude = [runner.get_rid()]
	return not runner.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
