class_name Stroll
extends RefCounted
## Lets somebody walk around: from one spot to the next along the paths, with
## time to stand still and look at something. Whoever walks makes room for the
## runner, looks up when they come close, and then goes on.

enum Doing { RESTING, WALKING, WATCHING }

## Closer than this the runner gets a look.
const NOTICE := 2.7
## Closer than this, and in front, there is no way past.
const BLOCKED := 0.72
const TURN := 4.2
## Everybody keeps to the right, so people meet each other with room to spare.
const LANE := 0.38
## How far apart they stay, and from how far they start to walk around somebody.
const ROOM := 0.85
const AHEAD := 1.9
## Somebody who comes by faster than this gets the road: from so many seconds
## before, with so much room, and at such a pace.
const FAST := 3.4
const WARNING := 0.34
const BERTH := 0.74
const HOP := 4.4

signal arrived(spot: StringName)
signal noticed
## Had to jump out of the way.
signal dodged

var doing := Doing.RESTING
## Meters per second, right now.
var speed := 0.0
var turn_rate := 0.0
var pace := 1.25
## Where to go: {spot, look (a point to look at), rest (seconds, from and to),
## tend}. The first one is where the day begins.
var places: Array = []
var here := &""
## Their own place, or "" for somebody who is on the road all day.
var home := &""
## How far they stay in the background away from there: InteractionTarget.passing.
var modesty := 1.1
## Stays where it is, whatever happens: in a conversation or in a scene.
var held := false
## Chooses the next place itself. Off for children who follow each other.
var wanders := true
## Busy with something on the ground.
var tending := false
## Everybody who may stand in the way.
var others: Array[TrailNPC] = []
## The land they walk on. A Callable, because the script of a person may not
## need the whole island: whoever loads a person would load a circle.
var ground := func(at: Vector2) -> Vector3: return Vector3(at.x, 0.0, at.y)
## Whether there is nothing in the way to step to a point next to them.
var has_room := func(_step: Vector2) -> bool: return true

var _who: Node3D
var _luck := RandomNumberGenerator.new()
var _route := PackedVector2Array()
var _leg := 0
var _rest := 0.0
var _look := Vector2.INF
var _patience := 0.0
var _shy := 0.0
var _going := &""
var _tend_next := false
## Whether the runner is close by, and where, seen from here.
var _company := false
var _guest := Vector2.INF
var _last := -1
## The step out of somebody's way. It does not count as walking.
var _aside := Vector2.ZERO
var _jumping := false

func setup(who: Node3D, where: Array, seed_value: int) -> void:
	_who = who
	places = where
	_luck.seed = seed_value
	stand_at(where[_luck.randi() % where.size()])

## Puts somebody down at a place, as if they had been there all along.
func stand_at(place: Dictionary) -> void:
	here = place.spot
	var at: Vector2 = VillagePaths.SPOTS[here]
	_aside = Vector2.ZERO
	_put(at)
	_look = place.get("look", Vector2.INF)
	tending = place.get("tend", false)
	_rest = _luck.randf_range(1.0, float((place.get("rest", Vector2(6.0, 12.0)) as Vector2).y))
	_route.clear()
	doing = Doing.RESTING
	speed = 0.0
	if _look.is_finite():
		_who.rotation.y = _toward(_look - at)

## Sets off to a spot. False when there is no way.
func walk_to(spot: StringName, place := {}) -> bool:
	var from := VillagePaths.nearest(_flat())
	var way := VillagePaths.route(from, spot)
	if way.is_empty():
		return false
	# Whoever is already past the first spot does not go back for it.
	if way.size() > 1 and _flat().distance_to(way[1]) < way[0].distance_to(way[1]):
		way.remove_at(0)
	_route = _to_the_right(way)
	_leg = 0
	_going = spot
	_look = place.get("look", Vector2.INF)
	_rest = _luck.randf_range((place.get("rest", Vector2(6.0, 12.0)) as Vector2).x, (place.get("rest", Vector2(6.0, 12.0)) as Vector2).y)
	tending = false
	_tend_next = place.get("tend", false)
	doing = Doing.WALKING
	return true

func is_walking() -> bool:
	return doing == Doing.WALKING and not held

## Nobody close by to look at.
func is_alone() -> bool:
	return doing == Doing.RESTING and not held and not _company

func is_home() -> bool:
	return doing == Doing.RESTING and here == home

## Where somebody is on the way to, or stands already.
func goal() -> StringName:
	return _going if doing != Doing.RESTING else here

## One look at the world. `runner` is where the runner is, seen from here, and
## `going` how fast they move. The answer is where this person looks, as a yaw.
func step(delta: float, runner: Vector3, going := Vector3.ZERO) -> float:
	_make_way(delta, runner, going)
	var away := Vector2(runner.x, runner.z).length() if absf(runner.y) < 2.4 else INF
	_shy = maxf(0.0, _shy - delta)
	_company = away < NOTICE
	_guest = Vector2(runner.x, runner.z)
	var yaw := _who.rotation.y
	var wanted := yaw
	if held:
		_brake(delta)
		if away < 6.0:
			wanted = _toward(Vector2(runner.x, runner.z))
		return _turned(yaw, wanted, delta)
	match doing:
		Doing.RESTING:
			_brake(delta)
			if away < NOTICE:
				wanted = _toward(Vector2(runner.x, runner.z))
				_meet(delta)
			elif _look.is_finite():
				wanted = _toward(_look - _flat())
			_rest -= delta
			if _rest <= 0.0 and wanders and away > NOTICE * 0.7:
				_choose()
		Doing.WALKING:
			wanted = _walk(delta, runner, away, yaw)
		Doing.WATCHING:
			_brake(delta)
			wanted = _toward(Vector2(runner.x, runner.z))
			_patience -= delta
			if away > NOTICE + 0.7 or _patience <= 0.0:
				_shy = 9.0
				doing = Doing.WALKING
	return _turned(yaw, wanted, delta)

func _walk(delta: float, runner: Vector3, away: float, yaw: float) -> float:
	if away < NOTICE and _shy <= 0.0 or away < BLOCKED and _in_front(runner, yaw):
		doing = Doing.WATCHING
		_patience = _luck.randf_range(2.4, 4.0)
		noticed.emit()
		return yaw
	var at := _flat()
	while _leg < _route.size() - 1 and at.distance_to(_route[_leg]) < (ROOM + 0.25 if is_taken(_route[_leg]) else 0.45):
		_leg += 1
	var ahead := _route[_leg] - at
	# Next to somebody who already stands there is close enough.
	if _leg == _route.size() - 1 and ahead.length() < (ROOM + 0.1 if is_taken(_route[_leg]) else 0.16 + speed * 0.12):
		_arrive()
		return yaw
	var wanted := _toward(_around(at, ahead.normalized()))
	var off := absf(angle_difference(yaw, wanted))
	var going := pace * clampf(cos(off), 0.0, 1.0)
	if _leg == _route.size() - 1:
		going = minf(going, 0.35 + ahead.length() * 1.6)
	speed = move_toward(speed, going, delta * 3.2)
	# Straight at the next spot from close by, along the nose from afar.
	var nose := Vector2(-sin(yaw), -cos(yaw))
	var direction := _around(at, nose.lerp(ahead.normalized(), 0.35).normalized())
	at += direction * minf(speed * delta, ahead.length())
	_put(at)
	return wanted

## Nobody stops a runner. Whoever stands in the line steps out of it, and back
## when it is quiet again.
func _make_way(delta: float, runner: Vector3, going: Vector3) -> void:
	var gap := Vector2(runner.x, runner.z)
	var pace_of := Vector2(going.x, going.z)
	var wanted := _aside if held else Vector2.ZERO
	if not held and absf(runner.y) < 2.4 and pace_of.length() > FAST:
		var soon := -gap.dot(pace_of) / pace_of.length_squared()
		var miss := gap + pace_of * soon
		if gap.length() < 2.2 or soon > 0.0 and soon < WARNING:
			wanted = _aside
		if soon > -0.05 and soon < WARNING and miss.length() < BERTH:
			var side := pace_of.orthogonal().normalized()
			if miss.dot(side) > 0.0:
				side = -side
			var more := side * (BERTH - miss.length() + 0.1)
			if not has_room.call(more):
				more = -side * (BERTH + miss.length() + 0.1)
				if not has_room.call(more):
					more = Vector2.ZERO
			wanted = (_aside + more).limit_length(1.7)
			if not _jumping and more != Vector2.ZERO:
				_jumping = true
				dodged.emit()
	if wanted == Vector2.ZERO:
		_jumping = false
	if wanted == _aside:
		return
	var at := _flat()
	_aside = _aside.move_toward(wanted, delta * (HOP if _jumping else 1.1))
	_put(at)

## The way past whoever stands or walks in it: on the side where there is most
## room, and else on the right.
func _around(at: Vector2, direction: Vector2) -> Vector2:
	var right := Vector2(-direction.y, direction.x)
	var aside := 0.0
	var gaps := PackedVector2Array()
	if _company:
		gaps.push_back(_guest)
	for other in others:
		if other != _who and other.is_here():
			gaps.push_back(Vector2(other.position.x, other.position.z) - at)
	for gap in gaps:
		var front := gap.dot(direction)
		var off := gap.dot(right)
		if front < -0.3 or front > AHEAD or absf(off) > ROOM:
			continue
		aside += (-1.0 if off > 0.02 else 1.0) * (ROOM - absf(off)) / ROOM * (1.0 - maxf(front, 0.0) / AHEAD)
	return (direction + right * clampf(aside * 1.9, -1.6, 1.6)).normalized()

## Whether somebody else stands at a point.
func is_taken(at: Vector2) -> bool:
	return others.any(func(other: TrailNPC) -> bool:
		return other != _who and other.is_here() and Vector2(other.position.x, other.position.z).distance_to(at) < 0.6)

func _arrive() -> void:
	doing = Doing.RESTING
	here = _going
	tending = _tend_next
	arrived.emit(here)

func _choose() -> void:
	if places.size() < 2:
		_rest = 10.0
		return
	var next := _luck.randi() % (places.size() - 1)
	if next >= _last and _last >= 0:
		next += 1
	_last = next
	if places[next].spot == here or not walk_to(places[next].spot, places[next]):
		_rest = 2.0

func _meet(_delta: float) -> void:
	if _shy <= 0.0:
		_shy = 9.0
		noticed.emit()

func _brake(delta: float) -> void:
	speed = move_toward(speed, 0.0, delta * 5.0)

func _turned(yaw: float, wanted: float, delta: float) -> float:
	var next := rotate_toward(yaw, wanted, TURN * delta * clampf(absf(angle_difference(yaw, wanted)) * 1.6, 0.05, 1.0))
	turn_rate = lerpf(turn_rate, angle_difference(yaw, next) / maxf(delta, 0.001), 1.0 - exp(-8.0 * delta))
	return next

func _in_front(runner: Vector3, yaw: float) -> bool:
	return absf(angle_difference(yaw, _toward(Vector2(runner.x, runner.z)))) < 1.1

## Where somebody would be if nobody had chased them off the path.
func _flat() -> Vector2:
	return Vector2(_who.position.x, _who.position.z) - _aside

func _put(at: Vector2) -> void:
	_who.position = ground.call(at + _aside)

static func _toward(way: Vector2) -> float:
	return atan2(-way.x, -way.y)

static func _to_the_right(way: PackedVector2Array) -> PackedVector2Array:
	var lane := PackedVector2Array()
	for i in way.size():
		var before := way[maxi(i - 1, 0)]
		var after := way[mini(i + 1, way.size() - 1)]
		# The end of a way is exactly where somebody has to be.
		var side := Vector2.ZERO if i == way.size() - 1 or before == after else (after - before).normalized().orthogonal() * -LANE
		lane.push_back(way[i] + side)
	return lane
