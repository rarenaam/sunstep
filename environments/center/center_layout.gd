class_name CenterLayout
extends RefCounted
## The battlefield around the crystal at The Center, and where everything on it
## stands. Places are meters from below the crystal: x to the east, y to the
## south.

const ID := "center"
const TITLE := "The Center"
## Further east than any other world.
const CENTER := Vector2(2000.0, -200.0)
const LIFT := 12.0
const DEPTH := 26.0
const OUTLINE := [30.0, 28.5, 30.5, 34.0, 38.0, 33.0, 30.0, 28.5, 30.0, 31.0, 28.5, 30.0, 31.5, 29.0, 30.5, 28.5]
## The steps below the crystal.
const DAIS := 5.2
const DAIS_FOOT := 6.8
const DAIS_TOP := 0.85
## The lowest point of the crystal, above the dais.
const CRYSTAL_FOOT := 3.6
const RIFT := Vector2(0.0, 34.6)
const ARRIVAL := Vector2(0.0, 30.2)
const RACK := Vector2(4.6, 30.6)
## Rifts keep opening here: a direction in degrees and how far out.
const GATES := [Vector2(-28.0, 24.5), Vector2(-62.0, 24.0), Vector2(-90.0, 25.0), Vector2(-118.0, 24.0), Vector2(-152.0, 24.5), Vector2(8.0, 24.0), Vector2(172.0, 24.5)]
## What is left of other worlds that came down here: place, size, turn in
## degrees. Everything below 2.6 meters can be climbed.
const RUINS := [
	[Vector2(11.5, 10.5), Vector3(4.2, 1.1, 1.7), 24.0], [Vector2(14.2, 12.0), Vector3(1.6, 2.3, 1.6), 10.0],
	[Vector2(-12.0, 9.0), Vector3(1.7, 1.2, 4.0), 18.0], [Vector2(-14.2, 5.4), Vector3(1.7, 4.8, 1.7), 40.0],
	[Vector2(-13.5, -9.0), Vector3(4.4, 1.0, 1.8), -32.0], [Vector2(-10.6, -12.6), Vector3(1.8, 2.2, 1.8), -20.0],
	[Vector2(12.5, -8.5), Vector3(1.8, 1.2, 4.4), -24.0], [Vector2(15.4, -4.8), Vector3(1.7, 5.4, 1.7), 12.0],
	[Vector2(0.5, -15.5), Vector3(4.6, 1.3, 1.6), 4.0], [Vector2(-3.8, -16.6), Vector3(1.6, 3.8, 1.6), 24.0],
	[Vector2(-7.5, 19.0), Vector3(3.6, 0.9, 1.4), 70.0], [Vector2(8.0, 20.5), Vector3(3.4, 0.9, 1.4), -66.0]
]
## Slabs that hang in the air, to jump away onto: place, height, size.
const LEDGES := [
	[Vector2(18.5, 8.0), 3.5, Vector3(3.0, 0.6, 3.0)], [Vector2(20.0, -1.5), 3.9, Vector3(2.8, 0.6, 3.2)],
	[Vector2(-17.5, 1.0), 3.4, Vector3(3.0, 0.6, 3.0)], [Vector2(-18.5, -7.5), 3.7, Vector3(3.2, 0.6, 2.8)],
	[Vector2(6.8, -18.2), 3.1, Vector3(2.8, 0.6, 2.8)]
]

static var _land: SkyIsle

static func land() -> SkyIsle:
	if _land == null:
		_land = SkyIsle.new(ID, CENTER, OUTLINE, LIFT, DEPTH, 0.62)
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

static func height(point: Vector2) -> float:
	var p := local(point)
	var away := p.length()
	var rough := 0.10 * sin(p.x * 0.42 + p.y * 0.27) + 0.08 * cos(p.y * 0.61 - p.x * 0.21)
	var base := LIFT + rough * smoothstep(DAIS_FOOT, 11.0, away)
	base += DAIS_TOP * (1.0 - smoothstep(DAIS, DAIS_FOOT, away))
	# A shallow bowl, so nobody walks off by accident.
	base += 1.1 * smoothstep(21.0, 29.0, away)
	# Whoever arrives looks down on all of it.
	base += 1.3 * smoothstep(24.5, 28.5, p.y)
	return base

## Meters to the nearest crack that runs out from the crystal, for the ground.
static func cover(isle: SkyIsle, point: Vector2) -> Color:
	var p := local(point)
	return Color(p.length() - DAIS_FOOT, clampf(p.length() * 0.1, 0.0, 6.0), isle.margin(point), 1.0)

static func tint(isle: SkyIsle, point: Vector2) -> Color:
	var p := local(point)
	var stone := Color("#6f6a78").lerp(Color("#8a7a70"), 0.5 + 0.5 * sin(p.x * 0.31 + 0.7) * cos(p.y * 0.27))
	return stone.lerp(Color("#4b4a5c"), 1.0 - smoothstep(0.4, 4.0, isle.margin(point)))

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
	p.y = minf(p.y, 25.5)
	var edge := land().rim(p.angle()) - room
	return p.limit_length(edge)

static func spot() -> IslandAtlas.Spot:
	return IslandAtlas.spot(ID)
