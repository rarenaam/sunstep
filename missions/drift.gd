class_name Drift
extends RefCounted
## The place between the worlds where missions happen: pieces of broken lands
## that no map knows. Every mission makes its own (see MissionPlan). This is
## what the rest of the game has to know about the one that is there now.

const ID := "drift"
const TITLE := "The Drift"
## Everything west of this line belongs to it.
const WEST := -900.0
## Two places to build in. While somebody is still in one of them, the next
## mission takes shape in the other.
const BAYS := [Vector2(-1500.0, 420.0), Vector2(-2300.0, 420.0)]

## The mission that is open now.
static var plan: MissionPlan
## One landing spot for every piece of land of the mission that is open.
static var spots: Array[IslandAtlas.Spot] = []

static func height(isle: SkyIsle, point: Vector2) -> float:
	var base := isle.lift + 0.10 * sin(point.x * 0.31 - point.y * 0.13) + 0.08 * cos(point.y * 0.35 + point.x * 0.15)
	for hill in isle.hills:
		base += hill.w * exp(-point.distance_squared_to(Vector2(hill.x, hill.y)) / (hill.z * hill.z))
	return base

static func track_distance(isle: SkyIsle, point: Vector2) -> float:
	var nearest := INF
	for i in range(1, isle.track.size()):
		nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(point, isle.track[i - 1], isle.track[i]).distance_to(point))
	return nearest

static func cover(isle: SkyIsle, point: Vector2) -> Color:
	var path := track_distance(isle, point) + sin(point.x * 1.7 + point.y * 0.8) * 0.19 - 1.15
	return Color(minf(path, ValleyGround.FAR_OFF), ValleyGround.FAR_OFF, isle.margin(point), 0.55)

static func tint(isle: SkyIsle, point: Vector2) -> Color:
	var variation := 0.5 + 0.23 * sin(point.x * 0.27 + point.y * 0.16) + 0.17 * cos(point.y * 0.43 - point.x * 0.27)
	var grass := isle.greenery[0].lerp(isle.greenery[1], variation)
	return grass.lerp(isle.greenery[1].lightened(0.16), (1.0 - smoothstep(0.3, 3.2, isle.margin(point))) * 0.50)
