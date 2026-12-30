extends RefCounted
## Crosses a row of flat stones the way a careful player would: runs to the
## edge, jumps, and steers for the middle of the next one. Only tests use it.

const EDGE := 0.30

var runner: SunskipRunner
## The middle of the top of every stone, and half its width.
var tops := PackedVector3Array()
var halves := PackedFloat32Array()
var index := -1
var _since := 0
var _still := 0

func plot(who: SunskipRunner, stones: Array) -> void:
	runner = who
	for stone: Vector4 in stones:
		tops.push_back(Vector3(stone.x, stone.y, stone.z))
		halves.push_back(stone.w * 0.5)

func on_last() -> bool:
	return index == tops.size() - 1 and runner.is_on_floor()

func command() -> MoveCommand:
	var order := MoveCommand.new()
	var feet := runner.global_position
	_since += 1
	if runner.is_on_floor():
		for i in range(index + 1, mini(index + 3, tops.size())):
			var at := feet - tops[i]
			if absf(at.x) < halves[i] + 0.3 and absf(at.z) < halves[i] + 0.3 and absf(at.y) < 0.3:
				index = i
	if index >= tops.size() - 1:
		var home := _flat(tops[-1] - feet)
		order.direction = home.normalized() if home.length() > 0.25 else Vector3.ZERO
		return order
	var goal := tops[index + 1]
	var way := _flat(goal - feet)
	if runner.is_on_floor():
		order.direction = way.normalized()
		var rise := goal.y - feet.y
		var gap := way.length() - halves[index + 1]
		_still = _still + 1 if runner.ground_speed < 0.4 else 0
		# From the ground as close as it takes, from a stone at its edge.
		if _since > 8 and (gap < 1.4 and rise > 0.3 if index < 0 else not _ground(feet + order.direction * EDGE)):
			order.jump = true
			order.holding_jump = true
			_since = 0
		elif index < 0 and _since > 8 and (_still > 20 or not _ground(feet + order.direction * EDGE)):
			order.jump = true
			order.holding_jump = true
			_since = 0
		return order
	order.holding_jump = runner.velocity.y > 0.0
	order.direction = way.normalized()
	var left := _time_down(feet.y, goal.y)
	var pace := _flat(runner.velocity).dot(way.normalized())
	if left > 0.02 and pace * left > way.length() + 0.2:
		order.direction = -way.normalized() if pace > 2.5 else Vector3.ZERO
	if way.length() < 0.25:
		order.direction = Vector3.ZERO
	# Too low to land on it: a hand on the edge.
	if runner.velocity.y < 1.0 and feet.y < goal.y - 0.05 and way.length() < halves[index + 1] + 0.9 and _since > 6 and runner.mode == RunnerMotor.Mode.AIR:
		order.jump = true
		_since = 0
	return order

func _time_down(from: float, to: float) -> float:
	var up := runner.velocity.y
	var time := 0.0
	var y := from
	while time < 2.5:
		time += 1.0 / 60.0
		up -= (20.0 if up > 0.0 else 25.0) / 60.0
		y += up / 60.0
		if up < 0.0 and y <= to:
			break
	return time

func _ground(at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.5, at + Vector3.DOWN * 0.7, runner.collision_mask)
	ray.exclude = [runner.get_rid()]
	return not runner.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

static func _flat(at: Vector3) -> Vector3:
	return at * Vector3(1, 0, 1)
