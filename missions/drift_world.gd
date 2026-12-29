class_name DriftWorld
extends Node3D
## Builds the land of one mission, a little in every frame, so that nobody
## notices while they are still talking to Tharser. It also moves the stones
## that move.

signal finished

## Milliseconds of work in one frame.
const BUDGET := 5.0
const TREES := {
	"meadow": ["oak", "oak", "willow", "gold"], "autumn": ["gold", "gold", "oak"], "pines": ["pine", "pine", "pine", "oak"],
	"blossom": ["blossom", "blossom", "willow"], "dusk": ["willow", "blossom", "pine", "pine"]
}

static var _ground: ShaderMaterial

var plan: MissionPlan
var done := false
## Seconds since the mission began. The host sets it for everybody.
var clock := 0.0
var loose: Array[LooseStone] = []
var anchor := DriftAnchor.new()
var crystals: Array[NullCrystal] = []
## Middles of the resting stones: a fall leads back to the last one.
var rests: Array[Transform3D] = []
var _rest_sizes := PackedVector2Array()
var _meadow: Meadow
var _plants: ValleyVegetation
var _hurry := false
var _since := 0
var _footprint := 0
var _random := RandomNumberGenerator.new()

func _init() -> void:
	name = "Drift"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -20

## Without `hurry` this takes about as long as saying yes to a mission.
func build(for_plan: MissionPlan, meadow: Meadow, plants: ValleyVegetation, hurry := false) -> void:
	plan = for_plan
	_meadow = meadow
	_plants = plants
	_hurry = hurry
	_random.seed = hash([plan.seed_value, plan.level, "land"])
	_since = Time.get_ticks_usec()
	_footprint = WorldKit.footprints.size()
	if _ground == null:
		_ground = Surfaces.finish(ValleyGround.LAND)
	for isle in plan.isles:
		isle.build(self, _ground)
		await _breathe()
	var masonry := DriftMasonry.new(plan)
	for part in plan.crossings.size():
		var crossing := plan.crossings[part]
		var root := Node3D.new()
		root.name = "Crossing_%d" % part
		root.position = crossing.from
		add_child(root)
		var pieces := Node3D.new()
		pieces.position = -crossing.from
		root.add_child(pieces)
		for piece in crossing.pieces:
			var stone := masonry.lay(pieces, piece)
			if stone != null:
				loose.append(stone)
			if piece.kind == "rest":
				rests.append(Transform3D(Basis(Vector3.UP, piece.yaw), piece.at))
				_rest_sizes.append(Vector2(piece.size.x, piece.size.z) * 0.5)
			await _breathe()
		var along := crossing.to - crossing.from
		var right := Vector3(-along.z, 0.0, along.x).normalized()
		for i in 1 + int(along.length() / 26.0):
			var side := 1.0 if _random.randf() < 0.5 else -1.0
			masonry.debris(pieces, crossing.from + along * _random.randf() + right * side * _random.randf_range(8.0, 19.0) + Vector3.UP * _random.randf_range(-5.0, 3.0), _random.randf_range(0.6, 1.7))
		WorldKit.bake_blocks(root, null, 26.0)
		await _breathe()
	var works := Node3D.new()
	works.name = "Ruins"
	add_child(works)
	anchor.name = "Anchor"
	anchor.position = plan.anchor
	anchor.rotation.y = plan.anchor_yaw
	works.add_child(anchor)
	anchor.build(masonry)
	for crystal in plan.crystals:
		if crystal.perch > 0.1:
			masonry.perch(works, crystal.foot + Vector3.DOWN * crystal.perch, crystal.perch, crystal.yaw)
		var body := NullCrystal.new()
		body.position = crystal.foot
		body.rotation.y = crystal.yaw
		add_child(body)
		crystals.append(body)
	await _breathe()
	var taken: Array[Vector3] = []
	for index in plan.isles.size():
		_place_ruins(works, masonry, index, taken)
		await _breathe()
	WorldKit.bake_blocks(works, null, 30.0)
	await _breathe()
	for index in plan.isles.size():
		_grow(index, taken)
		await _breathe()
	for isle in plan.isles:
		_meadow.sow_drift(isle, self, _footprint)
		await _breathe()
	WorldKit.footprints.resize(_footprint)
	done = true
	finished.emit()

## Finishes what is left within this frame.
func hurry() -> void:
	_hurry = true

func _breathe() -> void:
	if _hurry or Time.get_ticks_usec() - _since < BUDGET * 1000.0:
		return
	await get_tree().process_frame
	_since = Time.get_ticks_usec()

func dissolve() -> void:
	if not done:
		WorldKit.footprints.resize(_footprint)
	if _meadow != null:
		_meadow.forget(self)
	queue_free()

func advance(delta: float, feet: Vector3, standing: bool) -> void:
	clock += delta
	for stone in loose:
		stone.move(clock, delta, standing and not stone.swings() and stone.carries(feet))

## The resting stone below these feet, as the place to come back to.
func rest_below(feet: Vector3) -> Vector3:
	for i in rests.size():
		var at := rests[i].affine_inverse() * feet
		if absf(at.x) < _rest_sizes[i].x and absf(at.z) < _rest_sizes[i].y and absf(at.y) < 0.3:
			return rests[i].origin + Vector3.UP * 0.06
	return Vector3.INF

# --- What grows and what is left ---

func _free(index: int, at: Vector2, room: float) -> bool:
	var isle := plan.isles[index]
	if isle.margin(at) < room or Drift.track_distance(isle, at) < room + 1.3:
		return false
	if at.distance_to(plan.spots[index].arrival) < 3.4 + room or at.distance_to(Vector2(plan.anchor.x, plan.anchor.z)) < 6.0 + room:
		return false
	for crystal in plan.crystals:
		if crystal.isle == index and at.distance_to(Vector2(crystal.foot.x, crystal.foot.z)) < 2.6 + room:
			return false
	return true

func _scatter(isle: SkyIsle) -> Vector2:
	return isle.center + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * isle.reach

func _place_ruins(root: Node3D, masonry: DriftMasonry, index: int, taken: Array[Vector3]) -> void:
	var isle := plan.isles[index]
	var wanted := 1 + _random.randi() % 2
	for attempt in 24:
		if wanted == 0:
			return
		var at := _scatter(isle)
		if not _free(index, at, 1.9) or taken.any(func(other: Vector3) -> bool: return Vector2(other.x, other.z).distance_to(at) < 4.5):
			continue
		masonry.ruin(root, plan.ground(isle, at) + Vector3.DOWN * 0.10, _random.randf() * TAU)
		taken.append(Vector3(at.x, 1.8, at.y))
		wanted -= 1

func _grow(index: int, taken: Array[Vector3]) -> void:
	var isle := plan.isles[index]
	var buckets := {}
	var styles: Array = TREES[plan.land]
	var collect := func(model: String, at: Vector2, size: Vector3, yaw: float) -> void:
		if not buckets.has(model):
			buckets[model] = []
		buckets[model].append(Transform3D(Basis(Vector3.UP, yaw).scaled_local(size), plan.ground(isle, at) + Vector3.DOWN * 0.015))
	var area := PI * isle.reach * isle.reach
	for attempt in roundi(area * 0.07):
		var at := _scatter(isle)
		var factor := _random.randf_range(0.66, 1.18)
		if not _free(index, at, 1.5) or taken.any(func(other: Vector3) -> bool: return Vector2(other.x, other.z).distance_to(at) < 2.4 + other.y):
			continue
		var yaw := _random.randf() * TAU
		var size := Vector3(factor, factor * _random.randf_range(0.91, 1.12), factor)
		collect.call("trunk", at, size, yaw)
		collect.call(styles[_random.randi() % styles.size()], at, size, yaw)
		taken.append(Vector3(at.x, 1.4, at.y))
		var foot := plan.ground(isle, at)
		var trunk := CylinderShape3D.new()
		trunk.radius = factor * 0.28
		trunk.height = factor * 2.42
		WorldKit.collider(self, trunk, foot + Vector3.UP * trunk.height * 0.48)
		var crown := CylinderShape3D.new()
		crown.radius = factor * 1.59
		crown.height = size.y * 2.48
		WorldKit.collider(self, crown, foot + Vector3.UP * size.y * 4.0, 16)
	for attempt in roundi(area * 0.12):
		var at := _scatter(isle)
		if not _free(index, at, 0.5) or taken.any(func(other: Vector3) -> bool: return Vector2(other.x, other.z).distance_to(at) < 0.4 + other.y * 0.6):
			continue
		var model: String = ["flowers", "flowers", "fern", "flowers", "rock"][attempt % 5]
		collect.call(model, at, Vector3.ONE * _random.randf_range(0.65, 1.25), _random.randf() * TAU)
	var angle := 0.0
	while angle < TAU:
		angle += _random.randf_range(1.0, 2.4) / isle.rim(angle)
		collect.call("ivy", isle.edge_point(angle, 0.10), Vector3.ONE * _random.randf_range(0.75, 1.5), -angle + PI * 0.5)
	_plants.show_on(self, "Isle_%d" % index, buckets)
