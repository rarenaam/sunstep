class_name NightLayout
extends RefCounted
## The north quarter of Willow Run on its last evening, and the way out of it to
## the gate. None of it exists anymore, except in Owen's lantern. Places are
## meters from the middle of the square: x to the right and y away from the
## gate, so everybody here runs towards smaller numbers.

const ID := "memory"
const TITLE := "The last evening"
## Far away from everything else, past the bedroom.
const CENTER := Vector2(900.0, 1400.0)
const LIFT := 40.0
const START := Vector2(0.0, -2.6)
const GATE := Vector2(0.0, -222.0)
## Where the light begins, and where the memory stops: Owen never got further.
const LINE_START := 31.0
const STOP := -209.0
const TERRACE := 9.4
## Whoever falls comes back to the last of these.
const CHECKPOINTS := [START, Vector2(0.0, -30.4), Vector2(0.0, -61.6), Vector2(-0.9, -93.6), Vector2(-2.4, -114.0), Vector2(-2.4, -146.4),
	Vector2(-2.2, -181.0), Vector2(0.0, -208.4)]
## Height of the way, per place from south to north.
const PROFILE := [Vector2(-72.0, 0.0), Vector2(-108.0, 0.4), Vector2(-150.5, 0.4), Vector2(-206.0, TERRACE)]

## One piece of ground. It falls as a whole, with everything on it.
class Slab:
	var middle := Vector2.ZERO
	var size := Vector2.ZERO
	var top := 0.0
	## "square", "road", "bridge", "turf", "field", "steps" or "terrace".
	var kind := "road"
	## What stands on it: a name and the numbers that go with it.
	var things: Array = []

	func south() -> float:
		return middle.y + size.y * 0.5

	func north() -> float:
		return middle.y - size.y * 0.5

	func carries(point: Vector2, inset := 0.0) -> bool:
		return absf(point.x - middle.x) < size.x * 0.5 - inset and absf(point.y - middle.y) < size.y * 0.5 - inset

static var _land: SkyIsle
static var _slabs: Array[Slab] = []

## The middle of the whole evening, for the clouds around it.
static func heart() -> Vector2:
	return CENTER + Vector2(0.0, -100.0)

## The game wants to know which island somebody is on and how high it is. Its
## shape is never drawn: the ground is made of slabs.
static func land() -> SkyIsle:
	if _land == null:
		var outline := []
		for i in 64:
			var turn := i * TAU / 64.0
			outline.append(52.0 * 156.0 / Vector2(156.0 * cos(turn), 52.0 * sin(turn)).length())
		_land = SkyIsle.new(ID, heart(), outline, LIFT, 6.0)
	return _land

static func holds(point: Vector2) -> bool:
	return point.x > 700.0 and point.x < 1500.0 and point.y > 700.0

static func local(at: Vector3) -> Vector3:
	return at - Vector3(CENTER.x, LIFT, CENTER.y)

static func at(place: Vector2, height := 0.0) -> Vector3:
	return Vector3(CENTER.x + place.x, LIFT + ground(place) + height, CENTER.y + place.y)

static func spot() -> IslandAtlas.Spot:
	var found := IslandAtlas.Spot.new()
	found.island = ID
	found.rift = CENTER + START + Vector2(0.0, 2.4)
	found.arrival = CENTER + START
	return found

## How high the ground is here, above LIFT. Between two slabs it is what
## somebody would expect there.
static func ground(place: Vector2) -> float:
	for slab in slabs():
		if slab.carries(place):
			return slab.top
	var before: Vector2 = PROFILE[0]
	if place.y >= before.x:
		return before.y
	for next: Vector2 in PROFILE:
		if place.y >= next.x:
			return remap(place.y, before.x, next.x, before.y, next.y)
		before = next
	return TERRACE

static func slab_at(place: Vector2) -> Slab:
	for slab in slabs():
		if slab.carries(place):
			return slab
	return null

static func slabs() -> Array[Slab]:
	if _slabs.is_empty():
		_lay()
	return _slabs

# --- The way ---

static func _lay() -> void:
	# South of the square, towards the village that is still there today. This is
	# where it begins.
	for row in 2:
		for column in 3:
			_slab((column - 1) * 10.0, 12.1 + row * 11.15, 9.96, 11.11, 0.0, "road" if column == 1 else "turf",
				[] if column == 1 else [["tree", (column - 1) * 1.6, -2.0, 1.05], ["tree", (column - 1) * -2.2, 3.0, 0.9]])
	# The square, with the four houses Owen talks about.
	var houses := {Vector2i(0, 1): ["house", "BAKERY", 0], Vector2i(2, 1): ["house", "SCHOOL", 1], Vector2i(0, 3): ["house", "INN", 2], Vector2i(2, 3): ["house", "SMITHY", 3]}
	for row in 4:
		for column in 3:
			var things := []
			if houses.has(Vector2i(column, row)):
				things.append(houses[Vector2i(column, row)])
			elif column != 1:
				things.append_array([["lamp", (1 - column) * 3.4, 0.0], ["bench", (column - 1) * 1.2, 0.0] if row == 0 else ["tree", (column - 1) * 1.8, 0.4, 0.95]])
			elif row == 2:
				things.append(["well", 0.0, 0.6])
			_slab((column - 1) * 10.0, 2.4 - row * 8.2, 9.96, 8.16, 0.0, "square", things)
	# The road, with something in the way.
	_run(-26.3, [[8.6, 7.6, 0.0, 0.0, "road", [["lamp", 3.7, -1.8]]], [8.6, 7.4, 0.0, 0.0, "road", [["bales", 0.0, -0.6]]],
		[8.6, 7.4, 0.0, 0.0, "road", [["beam", 0.0, -1.2]]], [8.6, 7.0, 0.0, 0.0, "road", [["lamp", -3.7, -2.0]]],
		2.8, [8.6, 6.6, 0.0, 0.0, "road", [["lamp", 3.7, 1.4]]], [7.4, 6.4, 0.0, 0.0, "road", []]])
	for side: int in [-1, 1]:
		_slab(side * 9.9, -33.7, 11.0, 14.6, 0.0, "turf", [["house", "MILLER", 4], ["tree", 3.2, 4.9, 0.95]] if side < 0 else [["tree", 0.6, -3.0, 1.1], ["tree", -2.4, 3.6, 0.85], ["tree", 3.4, 2.0, 1.2]])
		_slab(side * 9.9, -48.4, 11.0, 14.6, 0.0, "turf", [["house", "WEAVER", 5], ["tree", -3.4, 5.2, 0.9]] if side > 0 else [["tree", -0.8, 3.4, 1.0], ["tree", 2.4, -3.6, 1.15], ["tree", -3.6, -2.0, 0.95]])
		_slab(side * 9.9, -65.0, 11.0, 12.9, 0.0, "turf", [["tree", side * 1.4, 2.6, 1.1], ["tree", side * 3.0, -3.4, 1.25]])
	# Fields on both sides. The cracks run through them as well.
	for side: int in [-1, 1]:
		for part: Array in [[28.8, 6.5, 15.1], [6.5, -9.9, 15.1], [-9.9, -26.3, 15.1], [-26.4, -41.0, 15.5], [-41.1, -55.7, 15.5], [-58.5, -71.5, 15.5]]:
			_field(side, part[0], part[1], part[2], 19.0, 0.0)
		for part: Array in [[-111.7, -125.7], [-125.8, -139.8], [-142.8, -150.0]]:
			_field(side, part[0], part[1], 7.0, 20.0, 0.4)
		for step in 5:
			_field(side, -150.2 - step * 10.8, -161.0 - step * 10.8, 4.7, 18.0, 0.55 + step * 1.8)
	# What was left of the bridge while they were on it.
	_run(-71.5, [2.5, [4.4, 6.0, 0.0, 0.1, "bridge", []], 2.5, [3.8, 5.4, 0.9, 0.35, "bridge", []], 2.7, [3.8, 5.0, -0.9, 0.2, "bridge", []],
		2.7, [3.8, 5.6, 0.5, 0.5, "bridge", []], 2.7, [4.8, 5.0, 0.0, 0.4, "bridge", []]])
	# The orchard.
	var north := -111.7
	for row in 5:
		if row == 4:
			north -= 2.9
		var long: float = [7.4, 7.4, 7.4, 6.0, 7.2][row]
		for side: int in [-1, 1]:
			var things := [["tree", side * 2.0, 1.8 - (row % 2) * 1.4, 0.86 + 0.09 * ((row + side) % 3)]]
			if row == 1:
				things.append(["trunk", 0.0, 0.4])
			elif row == 2:
				things.append(["fence", 0.0, -0.6])
			_slab(side * 3.45, north - long * 0.5, 6.86, long - 0.04, 0.4, "turf", things)
		north -= long
	# The hill, one ledge after another.
	for step in 10:
		for side: int in [-1, 1]:
			_slab(side * 2.3, -152.9 - step * 5.4, 4.56, 5.36, 0.4 + (step + 1) * 0.9, "steps", [["lamp", side * 1.7, 1.2]] if step % 4 == (1 if side < 0 else 3) else [])
	for row in 3:
		for column in 3:
			_slab((column - 1) * 7.3, -208.05 - row * 7.7, 7.26, 7.66, TERRACE, "terrace", [])

## Grass with trees on it, next to the way.
static func _field(side: int, south: float, north: float, from: float, wide: float, top: float) -> void:
	var things := []
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([side, roundi(south)])
	for i in 4:
		things.append(["tree", side * (-wide * 0.32 + i * wide * 0.215) + luck.randf_range(-1.0, 1.0), (south - north) * luck.randf_range(-0.36, 0.36), luck.randf_range(0.95, 1.55)])
	_slab(side * (from + wide * 0.5), (south + north) * 0.5, wide, south - north - 0.04, top, "field", things)

## Slabs one behind the other. A number between them is a gap.
static func _run(from: float, parts: Array) -> void:
	var at := from
	for part: Variant in parts:
		if part is float:
			at -= part
			continue
		_slab(part[2], at - part[1] * 0.5, part[0], part[1] - 0.04, part[3], part[4], part[5])
		at -= part[1]

static func _slab(x: float, y: float, wide: float, long: float, top: float, kind: String, things: Array) -> void:
	var slab := Slab.new()
	slab.middle = Vector2(x, y)
	slab.size = Vector2(wide, long)
	slab.top = top
	slab.kind = kind
	slab.things = things
	_slabs.append(slab)
