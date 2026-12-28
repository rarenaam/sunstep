class_name ExpansionLayout
extends RefCounted

const LODGE := Vector2(-18.3, 5.2)
const COTTAGE := Vector2(6.7, 7.7)
const STORE := Vector2(-17.2, 20.25)
const MILL := Vector2(3.2, -18.0)
const FOREST := [
	Vector3(-31.8, 0.41, -9.1), Vector3(-34.5, 0.89, -12.1),
	Vector3(-37.1, 1.17, -15.0), Vector3(-39.9, 1.35, -17.9),
	Vector3(-42.6, 1.38, -20.6), Vector3(-45.6, 1.62, -23.7)
]
const STONES_Z := -22.6
const FOOTBRIDGE_Z := 22.0
## Towers of the training circuit on Gale Meadow.
const TOWER := ValleyGround.GALE + Vector2(-1.1, 6.2)
const HIGH_LANDING := ValleyGround.GALE + Vector2(11.10, 6.2)
const SKY_BRIDGES := [[Vector2(-21.9, -2.0), Vector2(-29.6, -7.2)], [Vector2(-48.0, -29.6), Vector2(-47.6, -38.6)],
	[Vector2(-117.0, 66.4), Vector2(-119.2, 80.6)]]
## Open grass with a view to the east. Its trees are planted on their own.
const VIEWPOINT := Vector2(53.6, 26.6)
const EAST_MEADOW := Rect2(31.3, 6.0, 29.3, 27.0)
## The old route: worn paving to a broken arch, then what is left of a bridge.
const OLD_PATH := [Vector2(-6.2, -38.6), Vector2(-5.2, -41.6), Vector2(-5.4, -44.9)]
const OLD_ARCH := Vector2(-5.35, -45.2)
const OLD_ANCHOR := Vector2(-14.7, -67.6)
## Top of each floating remnant: x, height, z.
const OLD_STONES := [Vector3(-5.95, 13.70, -48.85), Vector3(-6.00, 14.30, -51.90), Vector3(-8.95, 14.70, -53.95), Vector3(-9.65, 16.25, -55.70)]

static func ground(point: Vector2, height := 0.0) -> Vector3:
	return Vector3(point.x, ValleyGround.height(point.x, point.y) + height, point.y)

## Ground position from Trail School coordinates.
static func school(point: Vector2, height := 0.0) -> Vector3:
	return ground(point + Vector2(ValleyGround.DAWN_ORIGIN.x, ValleyGround.DAWN_ORIGIN.z), height)

## Ground position on Gale Meadow, seen from its middle.
static func circuit(point: Vector2, height := 0.0) -> Vector3:
	return ground(point + ValleyGround.GALE, height)

static func forest_pad(index: int) -> Vector3:
	var point: Vector3 = FOREST[index]
	return ground(Vector2(point.x, point.z), point.y)

static func stream_step(index: int) -> Vector3:
	var z := STONES_Z + sin(index * 0.84) * 0.88
	var creek := ValleyGround.river_center(STONES_Z)
	var x := creek - 8.5 + index * 2.45
	return Vector3(x, maxf(ValleyGround.height(x, z) + 0.22, -0.10 + sin(index * 0.83) * 0.29), z)

## Where Marcus, Owen and Finn stand. Marcus teaches at Trail School on Dawn
## Isle, the others stay in the village.
static func stations() -> Array[Vector3]:
	return [school(Vector2(-7.1, 2.6)), ground(Vector2(0.38, 6.59)), ground(Vector2(3.44, 1.3))]

static func tower_y() -> float:
	return ground(TOWER).y + 3.65

static func reserved(point: Vector2) -> bool:
	for center: Vector2 in [LODGE, COTTAGE, STORE, MILL]:
		if point.distance_squared_to(center) < 20.0:
			return true
	for i in range(1, FOREST.size()):
		var a := Vector2(FOREST[i - 1].x, FOREST[i - 1].z)
		var b := Vector2(FOREST[i].x, FOREST[i].z)
		if Geometry2D.get_closest_point_to_segment(point, a, b).distance_to(point) < 2.4:
			return true
	for crossing: Array in SKY_BRIDGES:
		if Geometry2D.get_closest_point_to_segment(point, crossing[0], crossing[1]).distance_to(point) < 3.4:
			return true
	if point.distance_to(IslandAtlas.ISLANDS[IslandAtlas.HOME].spots[0][0]) < 4.5:
		return true
	if EAST_MEADOW.has_point(point) or Rect2(ValleyGround.GALE + Vector2(-15.0, -13.0), Vector2(29.0, 25.5)).has_point(point):
		return true
	return absf(point.y - STONES_Z) < 2.3 or absf(point.y - FOOTBRIDGE_Z) < 2.2

## Nothing tall grows on the old route, so the anchor can be seen from the arch.
static func on_old_route(point: Vector2) -> bool:
	if point.y > OLD_PATH[0].y + 1.0:
		return false
	return Geometry2D.get_closest_point_to_segment(point, OLD_PATH[0], OLD_ARCH).distance_to(point) < 2.6 \
		or point.distance_to(OLD_ANCHOR) < 5.4 \
		or Geometry2D.get_closest_point_to_segment(point, OLD_ANCHOR, Vector2(-8.6, -56.0)).distance_to(point) < 5.0

static func tokens() -> Dictionary:
	return {
		"plaza-garden": [ground(Vector2(-11.1,9.3), 0.94), 0],
		"mill-bench": [ground(MILL + Vector2(2.12,1.98), 0.92), 0],
		"mill-awning": [ground(MILL, 2.62) + Vector3(0,0,1.95), 1],
		"lodge-roof": [ground(LODGE, 4.17), 1],
		"cottage-roof": [ground(COTTAGE, 4.15), 1],
		"store-canopy": [ground(STORE, 2.55) + Vector3(1.20,0,2.50), 1],
		"school-hops": [school(Vector2(-10.58,-16.0), 2.39), 0],
		"school-boardwalk": [ValleyGround.DAWN_ORIGIN + Vector3(-19.1,2.31,-28.3), 0],
		"forest-first-gap": [forest_pad(2) + Vector3.UP * 0.89, 0],
		"forest-canopy": [forest_pad(5) + Vector3.UP * 0.88, 1],
		"forest-hidden-path": [ground(Vector2(-43.8,-25.5), 0.91), 0],
		"brook-stones": [stream_step(3) + Vector3.UP * 0.92, 0],
		"brook-footbridge": [Vector3(ValleyGround.river_center(FOOTBRIDGE_Z), 1.30, FOOTBRIDGE_Z), 0],
		"east-training": [circuit(Vector2(-9.2,-10.7), 0.91), 0],
		"east-wall-top": [circuit(Vector2(-9.4,0.25), 4.60) + Vector3(0,0,0.45), 2],
		"east-sky-gap": [Vector3(HIGH_LANDING.x, tower_y() + 1.22, HIGH_LANDING.y), 2],
		"sun-ridge": [ground(Vector2(-46.5,-46.0), 1.78), 1]
	}
