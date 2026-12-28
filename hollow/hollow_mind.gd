class_name HollowMind
extends RefCounted
## Decides where every one of the Hollow goes. Only the game that leads the
## attack thinks. The others see the outcome in its reports.

const Kind := HollowCreature.Kind
const Mood := HollowCreature.Mood
const FLOATING_STONE := 4
## Where Leeches sit and Gazers circle, seen from the well.
const SEAT := 3.05
const ORBIT := 4.35
const HOVER := 1.2
const HERALD_HOVER := 2.3
## Leeches leave runners alone who stand higher than this.
const LEAP_HEIGHT := 1.8

var random := RandomNumberGenerator.new()
var _defense: IslandDefense

func _init(defense: IslandDefense) -> void:
	_defense = defense
	random.randomize()

func think(foe: IslandDefense.Foe, delta: float) -> void:
	foe.clock += delta
	foe.rest = maxf(0.0, foe.rest - delta)
	match foe.kind:
		Kind.LEECH:
			_move_leech(foe)
		Kind.GAZER:
			_move_gazer(foe, delta)
		Kind.HERALD:
			_move_herald(foe, delta)

func seat(foe: IslandDefense.Foe, angle: float) -> void:
	foe.seat = angle
	foe.place = at_well(angle, SEAT, 0.0) if foe.kind == Kind.LEECH else at_well(angle, ORBIT, HOVER)
	foe.yaw = facing(foe.place, _defense.well_light())
	foe.mood = Mood.DRINKING

## Comes out of a dark crystal, on its way to a free place at the well.
func emerge(kind: Kind, stone: int) -> void:
	var at := Wellspring.perch(stone)
	var foe := _defense.add(kind, at + (Vector3.UP * 1.2 if kind == Kind.GAZER else Vector3.ZERO))
	foe.stone = stone
	foe.seat = _free_seat(foe, angle_of(at))
	foe.yaw = facing(at, _defense.well_light())
	if kind == Kind.LEECH:
		# The first hop goes down from the stone.
		var way := (at_well(foe.seat, SEAT, 0.0) - at) * Vector3(1, 0, 1)
		_hop(foe, at + way.normalized() * 3.4, 0.72)
	_defense.crystal(stone).throb()

## Of a few places on this side of the well, the one with the most room.
func _free_seat(foe: IslandDefense.Foe, side: float) -> float:
	var best := side
	var room := -1.0
	for i in 6:
		var angle := side + random.randf_range(-1.1, 1.1)
		var gap := PI
		for other: IslandDefense.Foe in _defense.foes.values():
			if other != foe and other.kind == foe.kind:
				gap = minf(gap, absf(angle_difference(angle, other.seat)))
		if gap > room:
			room = gap
			best = angle
	return best

func _move_leech(foe: IslandDefense.Foe) -> void:
	match foe.mood:
		Mood.COMING:
			if foe.span > 0.0:
				if _fly(foe, 0.55):
					foe.clock = 0.0
					if foe.place.distance_to(at_well(foe.seat, SEAT, 0.0)) < 0.3:
						foe.mood = Mood.DRINKING
						foe.yaw = facing(foe.place, _defense.well_light())
			elif foe.clock > 0.28 and not _wind_up(foe, 3.3):
				var way := (at_well(foe.seat, SEAT, 0.0) - foe.place) * Vector3(1, 0, 1)
				_hop(foe, foe.place + way.limit_length(1.8), 0.46)
		Mood.DRINKING:
			_wind_up(foe, 3.4)
		Mood.COILING:
			var prey := _defense.nearest_runner(foe.place, 6.0, LEAP_HEIGHT)
			if prey.is_finite() and foe.clock < 0.42:
				foe.to = prey
				foe.yaw = facing(foe.place, prey)
			if foe.clock > 0.60:
				var way := (foe.to - foe.place) * Vector3(1, 0, 1)
				_hop(foe, foe.place + way.normalized() * clampf(way.length() + 0.5, 1.5, 4.4), 0.50)
				foe.mood = Mood.LEAPING
		Mood.LEAPING:
			if _fly(foe, 0.85):
				foe.mood = Mood.COMING
				foe.clock = -0.5
				foe.rest = 3.0

## Crouches for a leap when a runner is close. Returns true if it does.
func _wind_up(foe: IslandDefense.Foe, reach: float) -> bool:
	if foe.rest > 0.0 or _defense.stage == IslandDefense.Stage.QUIET:
		return false
	var prey := _defense.nearest_runner(foe.place, reach, LEAP_HEIGHT)
	if not prey.is_finite():
		return false
	foe.mood = Mood.COILING
	foe.clock = 0.0
	foe.to = prey
	return true

func _hop(foe: IslandDefense.Foe, to: Vector3, span: float) -> void:
	var spot := Vector2(to.x, to.z)
	for i in 12:
		# Never over the edge of the island.
		if Wellspring.isle().margin(spot) > 0.5:
			break
		spot = spot.move_toward(Wellspring.WELL, 0.5)
	foe.from = foe.place
	foe.to = Vector3(spot.x, Wellspring.floor_at(spot), spot.y)
	foe.span = span
	foe.clock = 0.0
	foe.yaw = facing(foe.from, foe.to)

func _fly(foe: IslandDefense.Foe, height: float) -> bool:
	var part := clampf(foe.clock / foe.span, 0.0, 1.0)
	foe.place = foe.from.lerp(foe.to, part) + Vector3.UP * 4.0 * height * part * (1.0 - part)
	if part >= 1.0:
		foe.span = 0.0
		return true
	return false

func _move_gazer(foe: IslandDefense.Foe, delta: float) -> void:
	if foe.mood == Mood.DRINKING:
		foe.seat += delta * 0.24 * (1.0 if foe.id % 2 == 0 else -1.0)
	var spot := at_well(foe.seat, ORBIT, HOVER)
	var way := spot - foe.place
	var step := way.limit_length(2.7 * delta)
	foe.place += step
	if foe.mood == Mood.COMING:
		foe.yaw = facing(foe.place, spot) if way.length() > 1.5 else facing(foe.place, _defense.well_light())
		if way.length() < 0.2:
			foe.mood = Mood.DRINKING
	else:
		foe.yaw = facing(foe.place, _defense.well_light())

# --- The Herald ---

func _move_herald(foe: IslandDefense.Foe, delta: float) -> void:
	var over_well := at_well(0.0, 0.0, HERALD_HOVER)
	match foe.mood:
		Mood.COMING:
			foe.place = foe.place.move_toward(over_well, delta * (4.6 if foe.stone < 0 else 6.5))
			foe.yaw = facing(foe.place, over_well)
			if foe.place.distance_to(over_well) < 0.1:
				foe.mood = Mood.DRINKING
				foe.clock = 0.0
		Mood.DRINKING:
			var prey := _defense.nearest_runner(foe.place, 30.0)
			if prey.is_finite():
				foe.yaw = facing(foe.place, prey)
			foe.place = over_well
		Mood.FLEEING:
			var perch := Wellspring.perch(foe.stone) + Vector3.UP * 1.65
			foe.place = foe.place.move_toward(perch, delta * 10.0)
			foe.yaw = facing(foe.place, perch)
			if foe.place.distance_to(perch) < 0.1:
				foe.mood = Mood.CALLING
				foe.clock = 0.0
				for i in 2 + (_defense.crowd - 1) / 2:
					if _defense.foes.size() < 24:
						emerge(Kind.LEECH if i % 2 == 0 and foe.stone != FLOATING_STONE else Kind.GAZER, foe.stone)
		Mood.CALLING:
			var prey := _defense.nearest_runner(foe.place, 30.0)
			if prey.is_finite():
				foe.yaw = facing(foe.place, prey)
			if foe.clock > 13.0:
				foe.mood = Mood.COMING

## Hit, but not beaten: it flees to another stone.
func drive_off(foe: IslandDefense.Foe) -> void:
	var stones := range(Wellspring.PERCHES.size() - 1)
	stones.erase(foe.stone)
	foe.stone = stones[random.randi() % stones.size()]
	foe.mood = Mood.FLEEING
	foe.clock = 0.0

# --- Places ---

static func at_well(angle: float, away: float, height: float) -> Vector3:
	var point := Wellspring.WELL + Vector2.from_angle(angle) * away
	return Vector3(point.x, Wellspring.floor_at(point) + height, point.y)

static func angle_of(at: Vector3) -> float:
	return (Vector2(at.x, at.z) - Wellspring.WELL).angle()

static func facing(from: Vector3, to: Vector3) -> float:
	return atan2(from.x - to.x, from.z - to.z)
