class_name HomeLayout
extends RefCounted
## The bedroom where the story begins, and where everything in it stands. Places
## are meters from the middle of the floor: x to the right, y towards the door.

const ID := "room"
const TITLE := "Your room"
## Far away from everything else, so nothing of it shows outside the window.
const CENTER := Vector2(900.0, 300.0)
const LIFT := 40.0
const HALF := Vector2(4.6, 3.6)
const CEILING := 3.7
## Where the evening begins, and the way the runner looks then.
const START := Vector2(-1.3, 2.0)
## Where the crack opens, where Tharser stops, and where the runner stands then.
const RIFT := Vector2(2.1, -0.7)
const STRANGER := Vector2(0.75, 0.15)
const WITNESS := Vector2(-1.35, 0.75)

static var _land: SkyIsle

## The ground below the room. Nobody ever sees it, but the game wants to know
## where somebody stands.
static func land() -> SkyIsle:
	if _land == null:
		_land = SkyIsle.new(ID, CENTER, [9.0, 9.0, 9.0, 9.0], LIFT, 6.0)
	return _land

static func holds(point: Vector2) -> bool:
	return point.x > 700.0 and point.x < 1500.0 and point.y > -200.0 and point.y < 700.0

static func spot() -> IslandAtlas.Spot:
	var found := IslandAtlas.Spot.new()
	found.island = ID
	found.rift = CENTER + RIFT
	found.arrival = CENTER + START
	return found

static func at(place: Vector2, height := 0.0) -> Vector3:
	return Vector3(CENTER.x + place.x, LIFT + height, CENTER.y + place.y)
