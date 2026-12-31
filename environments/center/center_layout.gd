class_name CenterLayout
extends RefCounted
## The great arena below the crystal at The Center, and where everything on it
## stands. Places are meters from below the crystal: x to the east, y to the
## south.

const ID := "center"
const TITLE := "The Center"
## Further east than any other world.
const CENTER := Vector2(2000.0, -200.0)
const LIFT := 12.0
## How far the floor runs, and how far they come while they fight. The columns
## and the trees stand in between.
const EDGE := 49.0
const COURT := 42.0
## Only runners come this far south, to where the rift is.
const SOUTH := 34.0
## The crystal hangs so high above the middle of the floor.
const HEART := 17.1
## The arena was drawn with its broken roads elsewhere: turned like this, one of
## them ends at the rift.
const TURN := -22.5
const RIFT := Vector2(0.0, 45.6)
const ARRIVAL := Vector2(0.0, 36.6)
const RACK := Vector2(5.4, 35.4)
## Rifts keep opening here: a direction in degrees and how far out.
const GATES := [Vector2(-28.0, 32.5), Vector2(-62.0, 32.0), Vector2(-90.0, 33.0), Vector2(-118.0, 32.0), Vector2(-152.0, 32.5), Vector2(8.0, 32.0), Vector2(172.0, 32.5)]
## What came down on the floor: place, size, turn in degrees. Everything below
## 2.6 meters can be climbed.
const RUINS := [
	[Vector2(14.5, 13.0), Vector3(5.0, 1.1, 1.9), 24.0], [Vector2(18.0, 15.0), Vector3(1.9, 2.3, 1.9), 10.0],
	[Vector2(-15.0, 11.5), Vector3(1.9, 1.2, 4.8), 18.0], [Vector2(-18.4, 7.0), Vector3(1.9, 5.6, 1.9), 40.0],
	[Vector2(-17.0, -11.5), Vector3(5.2, 1.0, 2.0), -32.0], [Vector2(-13.4, -16.0), Vector3(2.0, 2.2, 2.0), -20.0],
	[Vector2(16.0, -10.8), Vector3(2.0, 1.2, 5.2), -24.0], [Vector2(19.8, -6.0), Vector3(1.9, 6.2, 1.9), 12.0],
	[Vector2(0.5, -19.5), Vector3(5.4, 1.3, 1.8), 4.0], [Vector2(-5.0, -21.2), Vector3(1.8, 4.4, 1.8), 24.0],
	[Vector2(-9.5, 24.5), Vector3(4.2, 0.9, 1.6), 70.0], [Vector2(10.0, 26.0), Vector3(4.0, 0.9, 1.6), -66.0]
]
## Slabs that hang in the air, to jump away onto: place, height, size.
const LEDGES := [
	[Vector2(23.0, 10.2), 3.5, Vector3(3.6, 0.6, 3.6)], [Vector2(24.6, -2.0), 4.1, Vector3(3.4, 0.6, 3.8)],
	[Vector2(-22.0, 1.4), 3.6, Vector3(3.6, 0.6, 3.6)], [Vector2(-22.6, -9.4), 3.9, Vector3(3.8, 0.6, 3.4)],
	[Vector2(8.6, -22.4), 3.2, Vector3(3.4, 0.6, 3.4)]
]

static var _land: SkyIsle

static func land() -> SkyIsle:
	if _land == null:
		_land = SkyIsle.new(ID, CENTER, [EDGE, EDGE, EDGE, EDGE], LIFT, 34.0, 1.0, 0.0)
	return _land

static func holds(point: Vector2) -> bool:
	return point.x > 1500.0

static func local(point: Vector2) -> Vector2:
	return point - CENTER

## A place on the ground, seen from below the crystal.
static func at(place: Vector2, up := 0.0) -> Vector3:
	return Vector3(CENTER.x + place.x, height(CENTER + place) + up, CENTER.y + place.y)

static func gate(number: int) -> Vector2:
	var entry: Vector2 = GATES[number]
	return Vector2.from_angle(deg_to_rad(entry.x)) * entry.y

static func height(_point: Vector2) -> float:
	return LIFT

## Whether something of this size can stand here without being inside a ruin.
static func is_free(p: Vector2, room: float) -> bool:
	return push_out(p, room).distance_squared_to(p) < 0.0001

## The nearest place outside of the ruins, and inside the edge.
static func push_out(p: Vector2, room: float) -> Vector2:
	for ruin: Array in RUINS:
		var size: Vector3 = ruin[1]
		var gap: Vector2 = p - ruin[0]
		var limit := maxf(size.x, size.z) * 0.5 + room
		if gap.length_squared() > limit * limit * 2.0:
			continue
		var turn: float = deg_to_rad(ruin[2])
		var inside := gap.rotated(turn)
		var half := Vector2(size.x, size.z) * 0.5 + Vector2(room, room)
		if absf(inside.x) >= half.x or absf(inside.y) >= half.y:
			continue
		var deep := half - inside.abs()
		if deep.x < deep.y:
			inside.x = half.x * (1.0 if inside.x >= 0.0 else -1.0)
		else:
			inside.y = half.y * (1.0 if inside.y >= 0.0 else -1.0)
		p = ruin[0] + inside.rotated(-turn)
	return keep_in(p, 2.2)

## Nobody of them goes up to where the visitors arrive.
static func keep_in(p: Vector2, room: float) -> Vector2:
	p.y = minf(p.y, SOUTH - 1.5)
	return p.limit_length(COURT - room)

static func spot() -> IslandAtlas.Spot:
	return IslandAtlas.spot(ID)
