class_name IslandAtlas
extends RefCounted
## Every island a runner can stand on: its name and its landing spots. A landing
## spot is where Tharser can open his rift and where travelers step out of it.
## A new island needs one entry here, next to its shape in ValleyGround.

const HOME := "willow"
const SCHOOL := "dawn"
const WELL := "wellspring"

## Per spot: the rift, where travelers arrive, and optionally the way they face
## in degrees. Without one they look away from the rift.
const ISLANDS := {
	HOME: {"name": "Willow Run", "spots": [
		[Vector2(-8.4, 3.0), Vector2(-6.15, 11.6), -7.0],
		[Vector2(34.2, 0.5), Vector2(35.8, -4.2)],
		[Vector2(1.8, -43.0), Vector2(0.3, -38.1)]]},
	"forest": {"name": "Juniper Walk", "spots": [[Vector2(-34.3, -21.9), Vector2(-33.8, -17.8)]]},
	"ridge": {"name": "Sun Ridge", "spots": [[Vector2(-42.9, -42.4), Vector2(-46.7, -42.8)]]},
	SCHOOL: {"name": "Dawn Isle", "spots": [[Vector2(-121.1, 60.4), Vector2(-117.0, 61.6), 6.8]]},
	"gale": {"name": "Gale Meadow", "spots": [[Vector2(-117.7, 86.2), Vector2(-119.6, 83.1)]]},
	WELL: {"name": "Wellspring", "spots": [[Wellspring.RIFT, Wellspring.ARRIVAL, 80.3]]},
	# Tharser only finds his way here once somebody has told him about it.
	"anchor": {"name": "Nameless Isle", "secret": "tharser_gate", "spots": [[Vector2(-11.3, -61.6), Vector2(-13.4, -66.1)]]},
	# Only the violet rift beside Owen leads here. Tharser stays away from it.
	BeyondLayout.ID: {"name": "The Beyond", "own_door": true, "spots": [[BeyondLayout.CENTER + BeyondLayout.RIFT, BeyondLayout.CENTER + BeyondLayout.ARRIVAL, 0.0]]},
	CenterLayout.ID: {"name": CenterLayout.TITLE, "spots": [[CenterLayout.CENTER + CenterLayout.RIFT, CenterLayout.CENTER + CenterLayout.ARRIVAL, 0.0]]}
}
## Heights above the edge of an island that count as being there.
const CEILING := 26.0
const FLOOR := -2.5

class Spot:
	var island := ""
	var number := 0
	var rift := Vector2.ZERO
	var arrival := Vector2.ZERO
	var heading := 0.0

	func arrival_point() -> Vector3:
		return ExpansionLayout.ground(arrival, 0.14)

	func facing() -> Vector3:
		return Vector3.FORWARD.rotated(Vector3.UP, heading)

	## Beside the rift, half a step in front of it.
	func stand() -> Vector2:
		var toward := (arrival - rift).normalized()
		return rift + toward * 1.25 + Vector2(toward.y, -toward.x) * 1.35

static func has(id: String) -> bool:
	return ISLANDS.has(id) or id in [Drift.ID, HomeLayout.ID, NightLayout.ID]

static func title(id: String) -> String:
	if id == Drift.ID:
		return Drift.TITLE
	if id == HomeLayout.ID:
		return HomeLayout.TITLE
	if id == NightLayout.ID:
		return NightLayout.TITLE
	return ISLANDS[id].name if ISLANDS.has(id) else ""

## Reached through a rift of its own, not through Tharser's.
static func has_own_door(id: String) -> bool:
	return id in [Drift.ID, HomeLayout.ID, NightLayout.ID] or ISLANDS.has(id) and ISLANDS[id].get("own_door", false)

static func spot(id: String, number := 0) -> Spot:
	if id == Drift.ID:
		return Drift.spots[number]
	if id == HomeLayout.ID:
		return HomeLayout.spot()
	if id == NightLayout.ID:
		return NightLayout.spot()
	var entry: Array = ISLANDS[id].spots[number]
	var found := Spot.new()
	found.island = id
	found.number = number
	found.rift = entry[0]
	found.arrival = entry[1]
	var away: Vector2 = entry[1] - entry[0]
	found.heading = deg_to_rad(entry[2]) if entry.size() > 2 else atan2(-away.x, -away.y)
	return found

static func count(id: String) -> int:
	if id in [HomeLayout.ID, NightLayout.ID]:
		return 1
	return Drift.spots.size() if id == Drift.ID else ISLANDS[id].spots.size()

static func nearest(id: String, at: Vector3) -> Spot:
	var best := 0
	var least := INF
	for i in count(id):
		var away := Vector2(at.x, at.z).distance_squared_to(spot(id, i).arrival)
		if away < least:
			least = away
			best = i
	return spot(id, best)

## The island under this point, or "" above the clouds and on scenery.
static func island_at(at: Vector3) -> String:
	var point := Vector2(at.x, at.z)
	var isle := ValleyGround.isle_at(point)
	if isle.margin(point) <= 0.0 or not has(isle.id):
		return ""
	var above := at.y - ValleyGround.height_on(isle, point.x, point.y)
	return isle.id if above > FLOOR and above < CEILING else ""

## Plants stay out of the way of whoever steps out of a rift.
static func keeps_clear(point: Vector2) -> bool:
	for id: String in ISLANDS:
		for entry: Array in ISLANDS[id].spots:
			if point.distance_squared_to(entry[0]) < 5.8 or point.distance_squared_to(entry[1]) < 1.7:
				return true
	return false
