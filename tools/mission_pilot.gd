extends RefCounted
## Runs a mission the way a decent player would: it sprints, jumps from the
## edge, pulls itself up and slides below what is low. The tests use it to see
## that whatever the generator comes up with can be done.

const FLOOR := 0.30

class Step:
	var at := Vector3.ZERO
	## Runs on to here once it stands on the piece.
	var out := Vector3.ZERO
	var kind := ""
	var piece := {}
	var half := Vector2(9, 9)

var plan: MissionPlan
var world: DriftWorld
var runner: SunskipRunner
var steps: Array[Step] = []
var index := 0
## Which step it was on when it fell.
var falls: Array[String] = []
var trace: Array[String] = []
var _stuck := 0.0
var _last := Vector3.ZERO
var _jumped := 0

func plot(run: MissionRun, who: SunskipRunner) -> void:
	plan = run.plan
	world = run.world
	runner = who
	steps.clear()
	index = 0
	for i in plan.isles.size():
		if i > 0:
			_add("land", plan.crossings[i - 1].to, _raise(plan.isles[i], plan.isles[i].track[1]), {})
		if i < plan.crossings.size():
			_add("land", _raise(plan.isles[i], plan.isles[i].track[1]), plan.crossings[i].from, {})
			for piece in plan.crossings[i].pieces:
				if piece.kind in ["rail", "gate"]:
					continue
				var size: Vector3 = piece.size
				var ahead := Vector3.FORWARD.rotated(Vector3.UP, piece.yaw + piece.get("turn", 0.0))
				var inset := minf(0.75, size.z * 0.42)
				var step := _add(piece.kind, piece.at - ahead * (size.z * 0.5 - inset), piece.at + ahead * (size.z * 0.5 - 0.05), piece)
				step.half = Vector2(size.x, size.z) * 0.5

func _raise(isle: SkyIsle, at: Vector2) -> Vector3:
	return plan.ground(isle, at)

func _add(kind: String, at: Vector3, out: Vector3, piece: Dictionary) -> Step:
	var step := Step.new()
	step.kind = kind
	step.at = at
	step.out = out
	step.piece = piece
	steps.append(step)
	return step

func done() -> bool:
	return index >= steps.size() - 1 and _flat(steps[-1].out - runner.global_position).length() < 1.2

func here() -> String:
	return "%s (step %d of %d)" % [steps[mini(index, steps.size() - 1)].kind, index, steps.size()]

## After a fall: go on from whatever is below.
func recover() -> void:
	falls.append(here())
	var best := 0
	var least := INF
	for i in steps.size():
		var away := minf(steps[i].at.distance_to(runner.global_position), steps[i].out.distance_to(runner.global_position))
		if away < least:
			least = away
			best = i
	index = best
	_stuck = 0.0

func command(delta: float) -> MoveCommand:
	var order := MoveCommand.new()
	order.sprint = true
	var feet := runner.global_position
	_jumped += 1
	var stand := runner.is_on_floor()
	# Which step is below.
	if stand:
		for i in range(mini(index + 3, steps.size() - 1), index, -1):
			if _on(steps[i], feet):
				index = i
				break
	var now := steps[index]
	if index + 1 >= steps.size():
		order.direction = _toward(now.out)
		if _flat(now.out - feet).length() < 0.8:
			order.direction = Vector3.ZERO
		return order
	var next := steps[index + 1]
	if next.kind == "wall":
		return _along_wall(order, now, next, stand)
	var goal := _place(next, 0.0)
	if not stand:
		return _fly(order, now, next, feet)
	# On the ground: to the far end of this piece, then on to the next.
	var out := now.out
	if not now.piece.is_empty() and now.kind == "drifter":
		out = _place(now, 0.0) + (now.out - now.piece.at)
	var ahead := _flat(goal - feet)
	var way := ahead.normalized()
	if _flat(out - feet).dot(_flat(now.out - now.at)) > 0.0 and _flat(out - feet).length() > 1.0 and now.half.y > 1.2:
		way = _toward(out)
	order.direction = way
	if now.kind == "deck":
		_hurdles(order, now, feet)
		if runner.ground_speed < 0.4 and _jumped > 30 and runner.stance.kind == RunnerStance.Kind.STAND and not order.toggle_crouch:
			# Stopped against the rail: over it with a jump.
			order.jump = true
			_jumped = 0
	var gap := ahead.length() - next.half.y
	var rise := goal.y - feet.y
	if next.kind == "ledge" or now.kind == "ledge" and rise > 0.6:
		if gap < 1.5 and _jumped > 12:
			order.jump = true
			order.holding_jump = true
			_jumped = 0
		return order
	if not _ground(feet + way * FLOOR) and _jumped > 6:
		if next.kind == "drifter" and not _worth_it(next, feet):
			order.direction = Vector3.ZERO
			return order
		order.jump = true
		order.holding_jump = true
		_jumped = 0
	return order

## Swinging stones are aimed at where they will be.
func _worth_it(_next: Step, _feet: Vector3) -> bool:
	return true

func _fly(order: MoveCommand, _now: Step, next: Step, feet: Vector3) -> MoveCommand:
	var goal := _place(next, 0.0)
	var left := _time_down(feet.y, goal.y)
	goal = _place(next, left)
	var way := _flat(goal - feet)
	var planar := _flat(runner.velocity)
	var twice := plan.kit >= MissionPlan.Kit.AWAKENED
	if next.kind == "ledge" and goal.y > feet.y - 0.2:
		order.direction = way.normalized()
		# Grabs the edge, unless the jump is high enough by itself.
		var up := maxf(0.0, runner.velocity.y)
		var clears := up > 1.6 or feet.y + up * up / 40.0 > goal.y + 0.02
		order.jump = way.length() < 2.6 and _jumped > 5 and goal.y > feet.y + 0.3 and not clears and runner.mode == RunnerMotor.Mode.AIR
		if order.jump:
			_jumped = 0
		return order
	var needed := way.length() - next.half.y * 0.6
	if twice and runner.velocity.y < -0.5 and not _ground(feet) and not _ground(feet + Vector3.DOWN * 0.6) and needed > planar.length() * left + 0.1 and _jumped > 8:
		order.jump = true
		_jumped = 0
	order.direction = way.normalized()
	if left > 0.02 and planar.dot(way.normalized()) * left > way.length() + 0.15:
		order.direction = -way.normalized() if planar.length() > 2.5 else Vector3.ZERO
	if way.length() < 0.25:
		order.direction = -planar.normalized() if planar.length() > 1.5 else Vector3.ZERO
	return order

func _along_wall(order: MoveCommand, now: Step, wall: Step, stand: bool) -> MoveCommand:
	var feet := runner.global_position
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, wall.piece.yaw)
	var right := ahead.cross(Vector3.UP)
	var hand: float = wall.piece.hand
	# The line to run on, at arm's length from the stones.
	var line: Vector3 = wall.piece.at - right * hand * (0.62 if not stand else 0.85)
	var side := _flat(line - feet).dot(right)
	var along := _flat(wall.piece.at - feet).dot(ahead)
	order.direction = (ahead + right * clampf(side * 1.2, -0.5, 0.5)).normalized()
	if stand:
		if along < wall.piece.size.z * 0.5 + 0.2 and absf(side) > 0.35 and now.half.y > 1.0 and _ground(feet + ahead * 0.8):
			order.direction = (right * signf(side) + ahead * 0.35).normalized()
		if not _ground(feet + ahead * FLOOR) and _jumped > 6:
			order.jump = true
			order.holding_jump = true
			_jumped = 0
		return order
	if runner.mode == RunnerMotor.Mode.WALL_RUN:
		order.direction = (ahead + right * hand * 0.12).normalized()
		return order
	if along < -wall.piece.size.z * 0.5 + 1.6 or runner._wall_elapsed > 0.9:
		index += 1
		return _fly(order, wall, steps[index + 1], feet) if index + 1 < steps.size() else order
	order.direction = (ahead + right * hand * 0.45).normalized()
	return order

func _hurdles(order: MoveCommand, deck: Step, feet: Vector3) -> void:
	for piece in _current().pieces:
		if piece.kind != "gate" or _flat(piece.at - deck.piece.at).length() > deck.half.y:
			continue
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, piece.yaw)
		var left := _flat(piece.at - feet).dot(ahead)
		# Too slow to slide? Then on hands and knees.
		var low := runner.stance.kind == RunnerStance.Kind.CROUCH
		if low:
			order.toggle_crouch = left < -1.1 and left > -1.8
			order.sprint = false
			if absf(left) < 2.0:
				continue
		elif left > 0.0 and left < 1.7 and runner.ground_speed < 0.6:
			order.toggle_crouch = true
			continue
		if left < 2.0 and left > -1.1:
			order.slide = left > 0.0 and runner.mode != RunnerMotor.Mode.SLIDE
			order.holding_slide = true

func _current() -> MissionPlan.Crossing:
	var best: MissionPlan.Crossing
	var least := INF
	for crossing in plan.crossings:
		var away := Geometry3D.get_closest_point_to_segment(runner.global_position, crossing.from, crossing.to).distance_to(runner.global_position)
		if away < least:
			least = away
			best = crossing
	return best

func _place(step: Step, later: float) -> Vector3:
	if step.kind != "drifter":
		return step.piece.at if not step.piece.is_empty() and step.half.y < 1.6 else step.at
	var swing: Vector3 = Basis(Vector3.UP, step.piece.yaw) * step.piece.swing
	return step.piece.at + swing * sin(((world.clock + later) / step.piece.period + step.piece.phase) * TAU)

func _on(step: Step, feet: Vector3) -> bool:
	if step.piece.is_empty():
		return _flat(step.at - feet).length() < 2.0 and absf(step.at.y - feet.y) < 1.5 or (step.kind == "land" and plan.isles.any(func(isle: SkyIsle) -> bool:
			var point := Vector2(step.at.x, step.at.z)
			return isle.margin(Vector2(feet.x, feet.z)) > 0.0 and isle.margin(point) > 0.0 and _flat(step.at - feet).dot(_flat(step.out - step.at)) < 0.4))
	var middle: Vector3 = _place(step, 0.0) if step.kind == "drifter" else step.piece.at
	var turn: float = step.piece.yaw + step.piece.get("turn", 0.0)
	var at := Basis(Vector3.UP, -turn) * (feet - middle)
	return absf(at.x) < step.half.x + 0.33 and absf(at.z) < step.half.y + 0.33 and absf(at.y) < 0.35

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

func _toward(at: Vector3) -> Vector3:
	return _flat(at - runner.global_position).normalized()

static func _flat(at: Vector3) -> Vector3:
	return at * Vector3(1, 0, 1)

# --- The Hollow ---

## The piece of land it stands on, or -1.
func isle() -> int:
	var feet := runner.global_position
	for i in plan.isles.size():
		if plan.isles[i].margin(Vector2(feet.x, feet.z)) > -0.6 and absf(feet.y - plan.isles[i].lift) < 6.0:
			return i
	return -1

## Breaks the crystals on this piece of land and lands on whoever is close.
## Gives null when there is nothing left to do here.
func hunt(field: MissionRun) -> MoveCommand:
	var here := isle()
	if here < 0:
		return null
	_jumped += 1
	var feet := runner.global_position
	var prey: HollowField.Foe = null
	for foe: HollowField.Foe in field.foes.values():
		var away := _flat(foe.place - feet).length()
		if foe.kind != HollowCreature.Kind.HERALD and foe.mood != HollowCreature.Mood.FLEEING and away < 5.0 and (prey == null or away < _flat(prey.place - feet).length()):
			prey = foe
	if prey != null and feet.y < plan.isles[here].lift + 1.0:
		return pounce(prey.middle())
	var stone := -1
	for i in plan.crystals.size():
		if plan.crystals[i].isle == here and field.standing >> i & 1 == 1 and (stone < 0 or _flat(plan.crystals[i].foot - feet).length() < _flat(plan.crystals[stone].foot - feet).length()):
			stone = i
	if stone < 0:
		return pounce(prey.middle()) if prey != null else null
	var crystal := plan.crystals[stone]
	var goal := crystal.foot
	if crystal.perch > 2.05 and feet.y < goal.y - 2.0:
		goal += Basis(Vector3.UP, crystal.yaw) * Vector3(0.0, 1.2 - crystal.perch, 1.65)
		var side := Basis(Vector3.UP, crystal.yaw) * Vector3(0.0, 0.0, 1.0)
		if _flat(feet - crystal.foot).normalized().dot(side) < 0.5:
			# Around it, to the side with the step.
			var around := crystal.foot + side * 5.0
			return _run_to(around if _flat(feet - crystal.foot).dot(side) > 0.0 or _flat(feet - crystal.foot).length() > 4.0 else crystal.foot + side.cross(Vector3.UP) * 5.0)
	return _run_to(goal)

func _run_to(goal: Vector3) -> MoveCommand:
	var order := MoveCommand.new()
	var feet := runner.global_position
	var way := _flat(goal - feet)
	order.direction = way.normalized() if way.length() > 0.15 else Vector3.ZERO
	var rise := goal.y - feet.y
	if runner.is_on_floor():
		order.jump = rise > 0.5 and way.length() < 2.6 and _jumped > 14
	else:
		order.jump = rise > 0.3 and way.length() < 1.9 and _jumped > 10 and runner.velocity.y < 2.0 and runner.mode == RunnerMotor.Mode.AIR
	if order.jump:
		_jumped = 0
	return order

## Runs up to one of them and comes down on top of it.
func pounce(middle: Vector3) -> MoveCommand:
	var order := MoveCommand.new()
	var feet := runner.global_position
	var away := _flat(middle - feet)
	order.direction = away.normalized() if away.length() > 0.2 else Vector3.ZERO
	if runner.is_on_floor():
		order.jump = away.length() < 3.0 and away.length() > 1.6 and runner.ground_speed > 3.0
		if away.length() <= 1.6:
			order.direction = -order.direction
	else:
		var left := _time_down(feet.y, middle.y + 0.4)
		var miss := away - _flat(runner.velocity) * left
		order.direction = miss.normalized() if miss.length() > 0.2 else Vector3.ZERO
	return order

## Waits for the charge of a Herald, steps aside and hits it afterwards.
func duel(foe: HollowField.Foe) -> MoveCommand:
	var away := _flat(foe.place - runner.global_position)
	var land := plan.isles[-1]
	var heart := Vector3(land.center.x, runner.global_position.y, land.center.y)
	if foe.mood == HollowCreature.Mood.LEAPING and foe.clock > foe.span:
		return pounce(foe.middle())
	var order := MoveCommand.new()
	order.sprint = true
	if foe.mood in [HollowCreature.Mood.COILING, HollowCreature.Mood.LEAPING]:
		# Out of the line it flies along.
		var line := _flat(foe.to - foe.place).normalized()
		var aside := line.cross(Vector3.UP)
		order.direction = aside if _flat(heart - runner.global_position).dot(aside) > 0.0 else -aside
	elif away.length() < 7.0:
		order.direction = (_flat(heart - runner.global_position).normalized() - away.normalized()).normalized()
	elif _flat(heart - runner.global_position).length() > 3.0:
		order.direction = _toward(heart)
	return order

## Everything together: the road, the Hollow and the ring at the end.
func play(field: MissionRun, delta: float) -> MoveCommand:
	var foe := field.herald()
	if isle() == plan.isles.size() - 1 and foe != null:
		return duel(foe)
	if plan.goal != MissionPlan.Goal.CROSSING and runner.is_on_floor() or _hunting:
		var order := hunt(field)
		if order != null:
			_hunting = true
			return _around(order)
		if _hunting:
			_hunting = false
			recover()
			falls.pop_back()
	var order := command(delta)
	return _around(order) if here().begins_with("land") and not done() else order

## Something stands in the way: a few steps to one side, then on.
func _around(order: MoveCommand) -> MoveCommand:
	if _veer > 0:
		_veer -= 1
		order.direction = order.direction.rotated(Vector3.UP, 1.3 * _side)
		return order
	_held = _held + 1 if runner.ground_speed < 0.5 and runner.is_on_floor() else 0
	if _held > 30:
		_held = 0
		_veer = 40
		_side = -_side
	return order

var _hunting := false
var _held := 0
var _veer := 0
var _side := 1.0
