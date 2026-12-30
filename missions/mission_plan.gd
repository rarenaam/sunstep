class_name MissionPlan
extends RefCounted
## One mission, made up from a level and a seed: which pieces of land there are,
## what lies between them and what there is to do. The same numbers always give
## the same mission, so friends only have to send each other those.

enum Goal { CROSSING, CLEANSING, HERALD }
## What the runner can do. Obstacles never ask for more than this.
enum Kit { BASIC, AWAKENED, INITIATE }

const RULES := preload("res://resources/mission_rules.tres")
const TITLES := ["Crossing", "Cleansing", "Herald"]
const LANDS := ["meadow", "autumn", "pines", "blossom", "dusk"]
const GREENS := {
	"meadow": [Color("#5d7b44"), Color("#8b9852")], "autumn": [Color("#8a7a3c"), Color("#b08f4a")],
	"pines": [Color("#456449"), Color("#6b8558")], "blossom": [Color("#5f8558"), Color("#93a868")],
	"dusk": [Color("#4a5f6a"), Color("#7a7f94")]
}
## Obstacles: the level they first appear on, the kit they take and how often.
const OBSTACLES := {
	"steps": [1, Kit.BASIC, 3.0], "beams": [1, Kit.BASIC, 2.0], "hurdles": [1, Kit.BASIC, 2.0], "climb": [2, Kit.BASIC, 2.0],
	"drifters": [3, Kit.BASIC, 2.4], "crumblers": [4, Kit.BASIC, 2.4], "leap": [2, Kit.AWAKENED, 2.4], "wall": [3, Kit.INITIATE, 2.6]
}
## How far a runner without any training comes on the longest jump, with a
## sprint, and what a second jump in the air adds.
const PACE := 9.5
const JUMP := 7.1
const SECOND_JUMP := 6.15
const RISING := 20.0
const FALLING := 25.0
## Between the rim of an island and the place to jump from.
const INSET := 0.9
const LOWEST := 2.0
const HIGHEST := 30.0
const FIRST_SHARE := 0.60
## About how far to the side a mission goes.
const BAY_WIDTH := 220.0

class Crossing:
	## Names of the obstacles in it, in order.
	var kinds: Array[String] = []
	## Every piece: kind, at (the middle of its top), yaw, size and what is
	## special about it. Its own -Z points along the way.
	var pieces: Array[Dictionary] = []
	var from := Vector3.ZERO
	var to := Vector3.ZERO

class Crystal:
	var isle := 0
	var foot := Vector3.ZERO
	## Height of the stone it grows on.
	var perch := 0.0
	var yaw := 0.0

var level := 1
var seed_value := 0
var kit := Kit.BASIC
var bay := 0
var goal := Goal.CROSSING
var land := "meadow"
var hardness := 0.0
var isles: Array[SkyIsle] = []
var spots: Array[IslandAtlas.Spot] = []
var crossings: Array[Crossing] = []
var crystals: Array[Crystal] = []
var anchor := Vector3.ZERO
var anchor_yaw := 0.0
## Seconds that a good run takes.
var par := 0.0
## Of all pieces, to know when somebody has fallen too far.
var tops := PackedVector3Array()
var middle := Vector2.ZERO
var _random := RandomNumberGenerator.new()

# The place where the next piece goes: meters ahead, to the right and up.
var _ahead := 0.0
var _side := 0.0
var _high := 0.0
## There is little room for a run up here.
var _slow := false
var _start := Vector3.ZERO
var _way := Vector2.ZERO
var _crossing: Crossing

var title: String:
	get: return TITLES[goal]

static func make(at_level: int, from_seed: int, with_kit := Kit.BASIC, in_bay := 0) -> MissionPlan:
	var plan := MissionPlan.new()
	plan.level = clampi(at_level, 1, 9999)
	plan.seed_value = from_seed & 0xffffffff
	plan.kit = with_kit
	plan.bay = in_bay
	plan._think()
	return plan

## The number of a mission in this land and with this goal, for the Developer
## Tools. "" and -1 stand for whatever comes, and so does something that this
## level does not have.
static func search(at_level: int, in_land := "", with_goal := -1) -> int:
	var number := randi()
	for i in 300:
		var dice := RandomNumberGenerator.new()
		dice.seed = hash([at_level, number])
		var choices := _first_choices(dice, at_level)
		if in_land in ["", choices[0]] and with_goal in [-1, choices[1]]:
			break
		number = randi()
	return number

## The land and the goal, which come before everything else.
static func _first_choices(dice: RandomNumberGenerator, at_level: int) -> Array:
	var choices := [LANDS[dice.randi() % LANDS.size()], Goal.CROSSING]
	if at_level % RULES.herald_every == 0:
		choices[1] = Goal.HERALD
	elif at_level >= RULES.hollow_from and (at_level == RULES.hollow_from or dice.randf() < 0.55):
		choices[1] = Goal.CLEANSING
	return choices

func _think() -> void:
	_random.seed = hash([level, seed_value])
	hardness = RULES.hardness(level)
	var choices := _first_choices(_random, level)
	land = choices[0]
	goal = choices[1]
	var count := RULES.isles(level)
	var heading := -PI * 0.5 + _random.randf_range(-0.2, 0.2)
	var place := Drift.BAYS[bay] as Vector2
	var first := _isle(place, _random.randf_range(9.0, 10.5), _random.randf_range(8.0, 14.0))
	_set_track(first, first.center - Vector2.from_angle(heading) * 5.0, first.center)
	_add_spot(first.center - Vector2.from_angle(heading) * 3.0, heading)
	var last_kind := ""
	for i in range(1, count):
		# It may wander, but bends back before it reaches the other bay.
		var adrift := (isles[-1].center.x - place.x) / BAY_WIDTH
		heading = clampf(heading + _random.randf_range(-0.55, 0.55) - adrift * 0.8, -PI * 0.5 - 0.7, -PI * 0.5 + 0.7)
		_leave(isles[-1], heading)
		for part in RULES.obstacles(level):
			if part > 0:
				_rest()
			last_kind = _obstacle(last_kind)
		_reach(i == count - 1)
	_place_hollow()
	_fill_in_hills()
	_weigh()

# --- Land ---

func _isle(at: Vector2, radius: float, lift: float) -> SkyIsle:
	var outline := []
	for i in 9:
		outline.append(radius * _random.randf_range(0.90, 1.12))
	var isle := SkyIsle.new(Drift.ID, at, outline, lift, radius * _random.randf_range(1.0, 1.35), 0.9)
	isle.greenery = PackedColorArray(GREENS[land])
	isles.append(isle)
	return isle

func _set_track(isle: SkyIsle, from: Vector2, to: Vector2) -> void:
	isle.track = PackedVector2Array([from, to])

func _add_spot(at: Vector2, heading: float) -> void:
	var spot := IslandAtlas.Spot.new()
	spot.island = Drift.ID
	spot.number = spots.size()
	spot.arrival = at
	var way := Vector2.from_angle(heading)
	spot.rift = at - way * 3.4
	spot.heading = atan2(-way.x, -way.y)
	spots.append(spot)

func ground(isle: SkyIsle, at: Vector2) -> Vector3:
	return Vector3(at.x, ValleyGround.height_on(isle, at.x, at.y), at.y)

# --- What lies between ---

func _leave(isle: SkyIsle, heading: float) -> void:
	var edge := isle.edge_point(heading, INSET)
	isle.track.append(edge)
	_crossing = Crossing.new()
	_crossing.from = ground(isle, edge)
	crossings.append(_crossing)
	_start = _crossing.from
	_way = Vector2.from_angle(heading)
	_ahead = INSET
	_side = 0.0
	_high = 0.0

## The next piece of land begins where the last obstacle ends.
func _reach(final: bool) -> void:
	var rise := _wander(0.5)
	_ahead += _gap(rise) + INSET
	_high += rise
	var heading := _way.angle()
	var landing := _spot_at(_ahead, _side)
	var radius := _random.randf_range(9.0, 12.0)
	if final:
		radius = 16.5 if goal == Goal.HERALD else 12.0
	var isle := _isle(landing + _way * radius, radius, 0.0)
	# The outline is known now, so the land can be moved until its rim fits.
	isle.center = landing + _way * (isle.rim(heading + PI) - INSET)
	isle.lift = _start.y + _high - ValleyGround.height_on(isle, landing.x, landing.y)
	_crossing.to = ground(isle, landing)
	var bend := isle.center + _way.orthogonal() * _random.randf_range(-2.0, 2.0)
	if final:
		bend = isle.center + _way * (isle.rim(heading) * (0.10 if goal == Goal.HERALD else 0.35))
		anchor = ground(isle, bend)
		anchor_yaw = atan2(-_way.x, -_way.y)
	_set_track(isle, landing, bend)
	_add_spot(landing + _way * 2.6, (bend - landing).angle())

func _spot_at(ahead: float, side: float) -> Vector2:
	return Vector2(_start.x, _start.z) + _way * ahead + Vector2(-_way.y, _way.x) * side

func _add(kind: String, length: float, size: Vector2, more := {}) -> Dictionary:
	var spot := _spot_at(_ahead + length * 0.5, _side)
	var piece := {"kind": kind, "at": Vector3(spot.x, _start.y + _high, spot.y), "yaw": atan2(-_way.x, -_way.y),
		"size": Vector3(size.x, size.y, length)}
	piece.merge(more, true)
	_crossing.pieces.append(piece)
	return piece

func _obstacle(last: String) -> String:
	var names: Array[String] = []
	var weights := PackedFloat32Array()
	for id: String in OBSTACLES:
		var traits: Array = OBSTACLES[id]
		if id == last or level < traits[0] or kit < traits[1] or id == "climb" and _start.y + _high > HIGHEST - 7.0:
			continue
		names.append(id)
		weights.append(traits[2])
	var kind := names[_random.rand_weighted(weights)]
	_crossing.kinds.append(kind)
	match kind:
		"steps": _steps()
		"beams": _beams()
		"hurdles": _hurdles()
		"climb": _climb()
		"drifters": _drifters()
		"crumblers": _crumblers()
		"leap": _leap()
		"wall": _wall()
	return kind

## Somewhere to breathe between two obstacles.
func _rest() -> void:
	var rise := _wander(0.4)
	_ahead += _gap(rise) * 0.85
	_high += rise
	_add("rest", 4.6, Vector2(3.6, 0.6))
	_ahead += 4.6
	_slow = true

## Up or down a little, back towards a height that suits the clouds.
func _wander(most: float) -> float:
	var y := _start.y + _high
	var low := -most if y > LOWEST + 2.5 else 0.1
	var high := most * 0.9 if y < HIGHEST else -0.1
	return _random.randf_range(low, high)

func _gap(rise: float) -> float:
	var share := lerpf(RULES.gap_share.x, RULES.gap_share.y, hardness) * _random.randf_range(0.88, 1.0)
	if _slow:
		# Whoever starts from standing still has to make it too.
		share = minf(share, FIRST_SHARE)
		_slow = false
	return reach(rise) * share

## Meters a sprinting jump carries, onto something this much higher.
static func reach(rise: float, twice := false) -> float:
	var up := JUMP / RISING
	var top := JUMP * JUMP / (2.0 * RISING)
	if twice:
		up += SECOND_JUMP / RISING
		top += SECOND_JUMP * SECOND_JUMP / (2.0 * RISING)
	return PACE * (up + sqrt(maxf(0.0, 2.0 * (top - rise) / FALLING)))

func _drift_aside(most: float) -> void:
	_side = clampf(_side + _random.randf_range(-most, most), -3.2, 3.2)

func _steps() -> void:
	var size := lerpf(RULES.stone_size.x, RULES.stone_size.y, hardness)
	for i in 3 + int(hardness * 3.0) + _random.randi() % 2:
		var rise := _wander(0.65)
		_ahead += _gap(rise) * 0.96
		_high += rise
		_drift_aside(lerpf(0.5, 1.5, hardness))
		var length := size * _random.randf_range(0.92, 1.15)
		_add("stone", length, Vector2(size * _random.randf_range(0.95, 1.2), _random.randf_range(0.5, 0.75)), {"turn": _random.randf_range(-0.2, 0.2)})
		_ahead += length

func _beams() -> void:
	var width := lerpf(RULES.beam_width.x, RULES.beam_width.y, hardness)
	for i in 2 + int(hardness * 2.0):
		_ahead += lerpf(1.3, 2.7, hardness)
		_high += _wander(0.25)
		var length := _random.randf_range(5.0, 7.5)
		var turn := _random.randf_range(0.10, 0.34) * (-1.0 if _side > 0.6 or (_side > -0.6 and _random.randf() < 0.5) else 1.0)
		var reach_ahead := cos(turn) * length
		var shift := sin(turn) * length
		_side += shift * 0.5
		var beam := _add("beam", reach_ahead, Vector2(width, 0.34))
		beam.size.z = length
		beam.yaw -= turn
		_side += shift * 0.5
		_ahead += reach_ahead

func _hurdles() -> void:
	for i in 1 + int(hardness * 2.4):
		if i > 0:
			_ahead += _gap(0.0)
		else:
			_ahead += 1.4
		var low := _random.randf() < 0.5
		var length := 12.6
		_add("deck", length, Vector2(2.7, 0.4))
		var from := _ahead
		_ahead = from + 3.4
		_add("gate" if low else "rail", 0.0, Vector2(2.7, 0.0))
		_ahead = from + 9.2
		_add("rail" if low else "gate", 0.0, Vector2(2.7, 0.0))
		_ahead = from + length

func _climb() -> void:
	_ahead += 1.4
	var count := 3 + int(hardness * 2.0)
	for i in count:
		_high += _random.randf_range(1.15, lerpf(1.55, 1.85, hardness))
		_drift_aside(0.7)
		# The last one has room to gather speed again.
		var length := lerpf(2.3, 1.8, hardness) if i < count - 1 else 4.0
		_add("ledge", length, Vector2(lerpf(2.6, 2.1, hardness), 3.0))
		_ahead += length + lerpf(0.5, 0.9, hardness)
	_ahead -= 0.3
	_slow = true

func _drifters() -> void:
	var size := lerpf(2.8, 1.9, hardness)
	for i in 2 + int(hardness * 2.4):
		var upright := _random.randf() < 0.35
		_ahead += _gap(0.0) * 0.82
		var period := lerpf(6.0, 4.0, hardness) * _random.randf_range(0.9, 1.15)
		var reach := lerpf(1.2, 2.4, hardness)
		_add("drifter", size, Vector2(size * 1.1, 0.5), {"swing": Vector3(0.0, 0.7, 0.0) if upright else Vector3(reach, 0.0, 0.0),
			"period": period, "phase": _random.randf()})
		_ahead += size

func _crumblers() -> void:
	var size := lerpf(2.2, 1.45, hardness)
	for i in 3 + int(hardness * 3.0):
		var rise := _wander(0.4)
		_ahead += _gap(rise) * 0.88
		_high += rise
		_drift_aside(0.8)
		_add("crumbler", size, Vector2(size * 1.05, 0.42), {"patience": lerpf(RULES.crumble.x, RULES.crumble.y, hardness), "turn": _random.randf_range(-0.12, 0.12)})
		_ahead += size

## A gap for a second jump in the air, or a dash.
func _leap() -> void:
	for i in 1 + int(hardness * 2.0):
		_ahead += reach(0.0, true) * lerpf(0.56, 0.78, hardness)
		_add("stone", 3.0, Vector2(2.8, 0.7), {"mark": true})
		_ahead += 3.0

func _wall() -> void:
	for i in 1 + int(hardness * 1.6):
		_ahead += 0.6 if i == 0 else 0.0
		_add("rest", 3.2, Vector2(3.6, 0.6))
		_ahead += 3.2
		var hand := 1.0 if (_side > 0.3 or absf(_side) <= 0.3 and _random.randf() < 0.5) else -1.0
		var length := 9.6
		var piece := _add("wall", length, Vector2(0.55, 4.4), {"hand": hand})
		var right := Vector3(-_way.y, 0.0, _way.x)
		# The path runs beside it, with the wall at arm's length.
		piece.at += right * hand * 1.30 + Vector3.UP * 3.3
		_ahead += lerpf(8.2, 9.4, hardness)
		_high -= 0.45
	_add("rest", 3.4, Vector2(4.4, 0.6))
	_ahead += 3.4

# --- The Hollow ---

func _place_hollow() -> void:
	if level < RULES.hollow_from:
		return
	var wanted := 0
	match goal:
		Goal.CLEANSING: wanted = mini(RULES.most_crystals, 2 + int(level * 0.45))
		Goal.HERALD: wanted = mini(RULES.most_crystals, int(level * 0.25))
		Goal.CROSSING: wanted = mini(RULES.most_crystals, int(level * 0.30))
	var homes := range(1, isles.size() - (1 if goal == Goal.HERALD else 0))
	if homes.is_empty():
		return
	for i in wanted:
		var index: int = homes[(homes.size() - 1 - i % homes.size())]
		_grow_crystal(index)

func _grow_crystal(index: int) -> void:
	var isle := isles[index]
	for attempt in 40:
		var turn := _random.randf() * TAU
		var at := isle.center + Vector2.from_angle(turn) * isle.rim(turn) * _random.randf_range(0.30, 0.72)
		if isle.margin(at) < 2.4 or Drift.track_distance(isle, at) < 2.9 or at.distance_to(spots[index].arrival) < 5.0:
			continue
		if index == isles.size() - 1 and at.distance_to(Vector2(anchor.x, anchor.z)) < 5.5:
			continue
		if crystals.any(func(other: Crystal) -> bool: return Vector2(other.foot.x, other.foot.z).distance_to(at) < 4.6):
			continue
		var crystal := Crystal.new()
		crystal.isle = index
		crystal.perch = [0.0, 0.0, 1.5, 1.5, 2.9][_random.randi() % (2 + int(hardness * 3.9))]
		crystal.foot = ground(isle, at) + Vector3.UP * crystal.perch
		crystal.yaw = _random.randf() * TAU
		crystals.append(crystal)
		return

## A little relief, away from everything that has a place of its own.
func _fill_in_hills() -> void:
	for index in isles.size():
		var isle := isles[index]
		for i in 2:
			var turn := _random.randf() * TAU
			var at := isle.center + Vector2.from_angle(turn) * isle.rim(turn) * 0.62
			var wide := _random.randf_range(2.0, 3.0)
			if Drift.track_distance(isle, at) < wide * 1.7 or at.distance_to(spots[index].arrival) < wide * 2.0:
				continue
			if crystals.any(func(other: Crystal) -> bool: return Vector2(other.foot.x, other.foot.z).distance_to(at) < wide * 2.0 + 1.0):
				continue
			isle.hills.append(Vector4(at.x, at.y, wide, _random.randf_range(0.5, 1.2)))

# --- Numbers ---

func _weigh() -> void:
	var meters := 0.0
	var count := 0
	for i in crossings.size():
		meters += crossings[i].from.distance_to(crossings[i].to)
		count += crossings[i].kinds.size()
		for piece in crossings[i].pieces:
			tops.append(piece.at)
	for isle in isles:
		meters += isle.reach * 1.7
		tops.append(Vector3(isle.center.x, isle.lift, isle.center.y))
		middle += isle.center / isles.size()
	var needed := crystals.size() if goal == Goal.CLEANSING else 0
	par = (8.0 + meters / 6.0 + count * 2.5 + needed * 7.0 + (40.0 if goal == Goal.HERALD else 0.0)) * lerpf(1.15, 1.0, hardness)

## The height below which nothing is left to land on around here.
func depth_at(at: Vector3) -> float:
	var lowest := INF
	var nearest := INF
	var closest := 0.0
	for top in tops:
		var away := Vector2(top.x - at.x, top.z - at.z).length_squared()
		if away < 200.0:
			lowest = minf(lowest, top.y)
		if away < nearest:
			nearest = away
			closest = top.y
	return minf(lowest, closest) if lowest < INF else closest

func length() -> float:
	return crossings.reduce(func(sum: float, part: Crossing) -> float: return sum + part.from.distance_to(part.to), 0.0) \
		+ isles.reduce(func(sum: float, isle: SkyIsle) -> float: return sum + isle.reach * 1.7, 0.0)
