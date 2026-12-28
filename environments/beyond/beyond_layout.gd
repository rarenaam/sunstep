class_name BeyondLayout
extends RefCounted
## The shape of The Beyond and where everything on it stands. Places are meters
## from the middle of the ritual platform: x to the east, y to the south.

const ID := "beyond"
## Far away from the valley, so neither of them ever shows behind the other.
const CENTER := Vector2(900.0, -900.0)
const LIFT := 6.0
const DEPTH := 30.0
const OUTLINE := [25.0, 26.5, 24.0, 25.5, 27.5, 26.0, 24.5, 25.5, 27.0, 24.5, 25.0, 27.0, 25.5, 24.0, 26.5, 25.0]
## All water lies at one level, so one mirror image serves every pool.
const WATER := LIFT - 0.34
const PLATFORM := 5.4
const PLATFORM_FOOT := 7.3
const PLATFORM_TOP := LIFT + 1.10
const POOL := Vector2(7.7, 13.3)
const CAUSEWAY := 1.75
## Two streams carry the rain over the edge: from, to and half their width.
const CHANNELS := [[Vector2(10.0, 1.6), Vector2(31.0, 5.2), 1.55], [Vector2(-10.0, 3.0), Vector2(-31.0, -1.2), 1.25]]
const PATH := [Vector2(0.0, 21.8), Vector2(0.3, 18.0), Vector2(-0.35, 14.6), Vector2(0.0, 11.6), Vector2(0.0, 6.0)]
const RIFT := Vector2(0.0, 22.4)
const ARRIVAL := Vector2(0.0, 17.6)
## Where somebody stands who speaks with the wizard.
const CIRCLE := Vector2(0.0, 3.0)
## The door next to Owen's stall in Willow Run, and where it lets people out.
const DOOR := Vector2(-2.35, 5.35)
const DOORSTEP := Vector2(-3.7, 8.3)

static func at(place: Vector2, height := 0.0) -> Vector3:
	return ExpansionLayout.ground(CENTER + place, height)

static func local(point: Vector2) -> Vector2:
	return point - CENTER

static func platform_center() -> Vector3:
	return Vector3(CENTER.x, PLATFORM_TOP, CENTER.y)

static func path_distance(p: Vector2) -> float:
	var nearest := INF
	for i in range(1, PATH.size()):
		nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(p, PATH[i - 1], PATH[i]).distance_to(p))
	return nearest

## Meters to the edge of the water, negative inside.
static func pool_edge(p: Vector2) -> float:
	var away := p.length()
	var edge := maxf(maxf(POOL.x - away, away - POOL.y - 0.5 * sin(p.angle() * 5.0 + 1.0)), -p.y - 2.4)
	if p.y > 0.0:
		edge = maxf(edge, CAUSEWAY - absf(p.x))
	for channel: Array in CHANNELS:
		var near := Geometry2D.get_closest_point_to_segment(p, channel[0], channel[1])
		edge = minf(edge, near.distance_to(p) - float(channel[2]) - 0.25 * sin(p.x * 0.9))
	return edge

static func height(point: Vector2) -> float:
	var p := local(point)
	var away := p.length()
	var rough := 0.17 * sin(p.x * 0.52 + p.y * 0.31) + 0.13 * cos(p.y * 0.77 - p.x * 0.24) + 0.05 * sin(p.x * 2.1 + p.y * 1.7)
	var base := LIFT + 0.18 + rough
	# The visitor starts high and looks down on the circle.
	base += 1.9 * smoothstep(11.6, 16.6, p.y)
	base += 1.5 * smoothstep(9.5, 17.0, -p.y)
	for hill: Array in [[Vector2(-15.0, 9.5), 4.2, 1.5], [Vector2(15.5, 12.0), 3.8, 1.1], [Vector2(17.5, -8.0), 4.6, 1.7], [Vector2(-17.5, -9.0), 5.0, 2.0]]:
		base += hill[2] * exp(-p.distance_squared_to(hill[0]) / (hill[1] * hill[1]))
	var path := path_distance(p)
	var trodden := LIFT + 0.10 + 1.9 * smoothstep(11.6, 16.6, p.y)
	base = lerpf(trodden, base, smoothstep(1.2, 2.9, path))
	if away < POOL.x + 0.6:
		base = lerpf(LIFT + 0.05, base, smoothstep(POOL.x - 0.4, POOL.x + 0.6, away))
	return lerpf(WATER - 0.75, maxf(base, WATER + 0.22), smoothstep(-0.95, 0.45, pool_edge(p)))

static func cover(isle: SkyIsle, point: Vector2) -> Color:
	var p := local(point)
	var path := path_distance(p) - 1.35 + 0.16 * sin(p.x * 2.3 + p.y * 1.1)
	return Color(minf(path, ValleyGround.FAR_OFF), clampf(pool_edge(p), -ValleyGround.FAR_OFF, ValleyGround.FAR_OFF), isle.margin(point), 1.0)

## Moss and grass that never saw a sun.
static func tint(isle: SkyIsle, point: Vector2) -> Color:
	var p := local(point)
	var green := Color("#5a6a3e").lerp(Color("#77507a"), 0.5 + 0.5 * sin(p.x * 0.41 + 1.3) * cos(p.y * 0.36))
	green = green.lerp(Color("#8a4a86"), 0.45 * smoothstep(0.2, 0.9, sin(p.x * 0.23 - p.y * 0.31)))
	return green.lerp(Color("#3d3b52"), 1.0 - smoothstep(0.2, 2.4, isle.margin(point)))

## The surface a foot would find: the platform and its steps, or the ground.
static func floor_at(p: Vector2) -> float:
	var ground := height(CENTER + p)
	var away := p.length()
	if away >= PLATFORM_FOOT:
		return ground
	return maxf(ground, lerpf(PLATFORM_TOP, LIFT + 0.05, clampf((away - PLATFORM) / (PLATFORM_FOOT - PLATFORM), 0.0, 1.0)))

## Free ground for plants and stones.
static func open_ground(p: Vector2, room: float) -> bool:
	return p.length() > PLATFORM_FOOT + 0.5 + room and path_distance(p) > 1.5 + room and pool_edge(p) > 0.25 + room * 0.5 \
		and p.distance_to(ARRIVAL) > 2.6 + room and ValleyGround.find_isle(ID).margin(CENTER + p) > 0.7 + room * 0.6

## The violet rift beside Owen lets people out here.
static func doorstep() -> IslandAtlas.Spot:
	var spot := IslandAtlas.Spot.new()
	spot.island = IslandAtlas.HOME
	spot.rift = DOOR
	spot.arrival = DOORSTEP
	var away := DOORSTEP - DOOR
	spot.heading = atan2(-away.x, -away.y)
	return spot
