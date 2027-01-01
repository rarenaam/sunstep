class_name ValleyVegetation
extends Node3D

const STYLES := ["oak", "willow", "gold", "pine", "blossom"]
## Every plant and tree follows from these numbers. Each island has its own, so
## that a change on one of them moves no tree on another.
const FIRST_PLANT := -1504898356299918171
const GROWTH := {
	"willow": -6250958705575210655, "forest": 2145620028767991583, "ridge": -1390622773431959473,
	"dawn": -566436015150638615, "islet_a": -4631982242627732661, "islet_b": 6621618375754555869,
	"islet_c": 8019642475026098575, "anchor": -986706226706796373, "islet_e": -3293979574201894921,
	"islet_f": 4681998796639424337, "islet_g": -1605461560551301381, "islet_h": -5352779301041113291,
	"islet_i": 1689035983369289317, "far_a": 7420219299084871773, "far_b": -7218895410701003103,
	"far_c": -7766625591186579365, "far_d": -776233141654710877, "far_e": 4933253820354149101,
	"gardens": -3124587289694891547
}
const WELLSPRING_SEED := 90217
const GALE_SEED := 6143
const MEADOW_SEED := 2718
## Trees also have a light version. It casts their shadow and stands in for
## them from this distance on.
const FAR_TREE := 60.0
const WALKABLE := ValleyGround.WALKABLE
const PEBBLE := 0.28

var _random := RandomNumberGenerator.new()
var _trees: Array[Vector2] = []
var _layers: Dictionary = {}
var _light: Dictionary = {}
var _host: Node3D = self

func build(wellspring: EssenceLand) -> void:
	var forge := PlantForge.new(572401)
	_layers = {
		"trunk": forge.trunk(), "ivy": forge.ivy(), "fern": forge.bush(), "grass": forge.tuft(),
		"flowers": forge.flowers(), "rock": forge.rock()
	}
	for style: String in STYLES:
		_layers[style] = forge.pine() if style == "pine" else forge.crown(style)
		_light[style] = forge.pine(true) if style == "pine" else forge.crown(style, true)
		_layers[style + "_far"] = _light[style]
	_light["trunk"] = forge.trunk(true)

	_random.seed = 572401
	_random.state = FIRST_PLANT
	var buckets := {}
	var curated := [
		Vector4(-15.65, 0.3, 1.18, 2), Vector4(-22.8, 7.7, 0.96, 0),
		Vector4(-12.8, 18.3, 0.88, 1), Vector4(-2.2, 18.6, 1.05, 0),
		Vector4(3.0, 12.5, 0.80, 1), Vector4(10.8, 2.45, 1.08, 1),
		Vector4(8.7, -11.2, 0.94, 1), Vector4(28.3, 0.2, 1.24, 0),
		Vector4(26.0, -11.3, 1.12, 2), Vector4(34.0, -19.0, 1.11, 0),
		Vector4(-26.5, -12.0, 0.92, 0), Vector4(-27.3, -28.5, 1.13, 1),
		Vector4(-18.0, -35.6, 1.30, 2), Vector4(-5.3, -37.9, 1.03, 0),
		Vector4(1.7, -32.0, 0.91, 1), Vector4(-38.1, -26.0, 0.98, 2),
		Vector4(-41.1, -52.1, 0.87, 0),
		Vector4(-34.2,-7.2,0.98,3), Vector4(-35.6,-18.9,1.10,3),
		Vector4(-41.9,-12.1,1.08,3), Vector4(-49.3,-19.0,1.30,3)
	]
	for tree in curated:
		if ValleyGround.vegetation_allowed(Vector2(tree.x, tree.y), 0.4) and not ExpansionLayout.reserved(Vector2(tree.x, tree.y)):
			_plant_tree(buckets, Vector2(tree.x, tree.y), tree.z, int(tree.w))

	for isle in ValleyGround.isles():
		if GROWTH.has(isle.id):
			_random.state = GROWTH[isle.id]
			_grow(buckets, isle)
	_random.state = GROWTH.gardens
	_plant_gardens(buckets)
	_plant_tree(buckets, Vector2(-20.5, -66.7), 0.88, 4)
	_plant_ring(buckets)
	_random.seed = GALE_SEED
	_grow(buckets, ValleyGround.find_isle("gale"))
	_random.seed = MEADOW_SEED
	_plant_meadow(buckets)
	_show_batches(buckets, null)

	_random.seed = WELLSPRING_SEED
	buckets = {}
	_grow(buckets, ValleyGround.find_isle("wellspring"))
	_show_batches(buckets, wellspring)

func _show_batches(buckets: Dictionary, land: EssenceLand) -> void:
	for tile_key: Vector2i in buckets:
		var tile: Dictionary = buckets[tile_key]
		for model: String in tile:
			_make_batch(model, tile_key, tile[model], land)

func _grow(buckets: Dictionary, isle: SkyIsle) -> void:
	var walkable := isle.id in WALKABLE
	var far := isle.id.begins_with("far")
	var area := PI * isle.reach * isle.reach
	var size := 2.0 if far else 1.0
	for attempt in roundi(area * (0.050 if not far else 0.030)):
		var point := _scatter(isle)
		if not ValleyGround.vegetation_allowed(point, 2.35 if walkable else 1.0) or _near_tree(point, (4.9 if walkable else 3.2) * size):
			continue
		if walkable and (ExpansionLayout.reserved(point) or Wellspring.keeps_clear(point)):
			continue
		# Keep the plaza and the houses around it open.
		if point.x > -20.0 and point.x < 10.0 and point.y > -6.0 and point.y < 17.0:
			continue
		var style := 1 if ValleyGround.river_edge(point.x, point.y) < 4.0 else 0
		if attempt % 9 == 1:
			style = 2
		elif isle.id in ["forest", "ridge", "far_b", "far_d"] and attempt % 4 != 0:
			style = 3
		elif isle.id in ["dawn", "wellspring", "gale"] and attempt % 2 == 0 or attempt % 13 == 5:
			style = 4
		_plant_tree(buckets, point, _random.randf_range(0.70, 1.39) * size, style, walkable, far)

	if far:
		return
	for attempt in roundi(area * 0.40):
		var point := _scatter(isle)
		if ValleyGround.vegetation_allowed(point, -0.02):
			var factor := _random.randf_range(0.60, 1.30)
			var model := "grass"
			if attempt % 23 == 0:
				model = "fern"
			elif attempt % 14 == 0:
				model = "flowers"
			elif attempt % 45 == 0:
				model = "rock"
			if model in ["fern", "rock"] and (ExpansionLayout.reserved(point) or Wellspring.keeps_clear(point)):
				continue
			_collect(buckets, model, point, Vector3.ONE * factor)
		elif attempt % 3 == 0 and absf(point.y - ValleyGround.BRIDGE_Z) > 3.6:
			var shoreline := ValleyGround.river_edge(point.x, point.y)
			if shoreline > -0.80 and shoreline < 0.25 and isle.margin(point) > 1.0:
				_collect(buckets, "rock", point, Vector3(0.98, 0.59, 0.73) * _random.randf_range(0.44, 1.15))

	# Bushes and trailing ivy soften the cliff edge.
	var angle := 0.0
	while angle < TAU:
		angle += _random.randf_range(1.1, 2.6) / isle.rim(angle)
		var edge := isle.edge_point(angle, 0.10)
		if ValleyGround.river_edge(edge.x, edge.y) < 0.5:
			continue
		_collect(buckets, "ivy", edge, Vector3.ONE * _random.randf_range(0.75, 1.5), -angle + PI * 0.5)
		if _random.randf() < 0.30 and ValleyGround.trail_distance(edge) > 3.0:
			_collect(buckets, "fern" if _random.randf() < 0.7 else "rock", isle.edge_point(angle, 0.65), Vector3.ONE * _random.randf_range(0.7, 1.25))

## The East Meadow is open grass with a few loose groups of trees and bushes.
func _plant_meadow(buckets: Dictionary) -> void:
	var field := ExpansionLayout.EAST_MEADOW
	for attempt in 90:
		var point := field.position + Vector2(_random.randf(), _random.randf()) * field.size
		if not ValleyGround.vegetation_allowed(point, 1.6) or point.distance_to(ExpansionLayout.VIEWPOINT) < 5.5:
			continue
		if attempt < 34 and not _near_tree(point, 5.6):
			_plant_tree(buckets, point, _random.randf_range(0.82, 1.28), [0, 0, 2, 4][attempt % 4])
		elif attempt >= 34 and not _near_tree(point, 1.7):
			_collect(buckets, ["flowers", "fern", "flowers", "rock"][attempt % 4], point, Vector3.ONE * _random.randf_range(0.8, 1.3))

func _scatter(isle: SkyIsle) -> Vector2:
	return isle.center + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * isle.reach

func _plant_tree(buckets: Dictionary, point: Vector2, factor: float, style: int, solid := true, far := false) -> void:
	var model: String = STYLES[style] + ("_far" if far else "")
	var yaw := _random.randf_range(-PI, PI)
	var size := Vector3(factor, factor * _random.randf_range(0.91, 1.12), factor)
	_collect(buckets, "trunk", point, size, yaw)
	_collect(buckets, model, point, size, yaw)
	_trees.push_back(point)
	if not solid or ExpansionLayout.on_old_route(point):
		return
	var shape := CylinderShape3D.new()
	shape.radius = factor * 0.28
	shape.height = factor * 2.42
	WorldKit.collider(self, shape, Vector3(point.x, ValleyGround.height(point.x, point.y) + shape.height * 0.48, point.y))
	var crown := CylinderShape3D.new()
	crown.radius = factor * 1.59
	crown.height = size.y * 2.48
	WorldKit.collider(self, crown, Vector3(point.x, ValleyGround.height(point.x, point.y) + size.y * 4.0, point.y), 16)

func _near_tree(point: Vector2, within: float) -> bool:
	for tree in _trees:
		if tree.distance_squared_to(point) < within * within:
			return true
	return false

## A full bush would cover whoever stands behind it.
func _hides_somebody(point: Vector2) -> bool:
	for station in ExpansionLayout.stations():
		if Vector2(station.x, station.z).distance_to(point) < 1.9:
			return true
	return false

func _collect(buckets: Dictionary, model: String, point: Vector2, size: Vector3, yaw := -10.0) -> void:
	var tile := Vector2i(floori(point.x / 25.0), floori(point.y / 25.0))
	if not buckets.has(tile):
		buckets[tile] = {}
	if not buckets[tile].has(model):
		buckets[tile][model] = []
	if yaw < -8.0:
		yaw = _random.randf_range(-PI, PI)
	if model in ["fern", "rock"] and IslandAtlas.keeps_clear(point):
		return
	if model != "grass" and model != "flowers" and model != "ivy" and ExpansionLayout.on_old_route(point):
		return
	# Nor does a rock lie where people walk, or step aside for somebody.
	if model == "rock" and minf(VillagePaths.distance(point) - 0.75, ValleyGround.trail_distance(point)) < 0.75 + size.x * 0.85:
		return
	if model == "fern" and _hides_somebody(point):
		size *= 0.55
	var axes := Basis(Vector3.UP, yaw).scaled_local(size)
	var where := Vector3(point.x, ValleyGround.height(point.x,point.y) - 0.015, point.y)
	buckets[tile][model].append(Transform3D(axes, where))

## The same plants on land that comes and goes, such as that of a mission.
## `plants` holds the places for every model.
func show_on(parent: Node3D, title: String, plants: Dictionary) -> void:
	_host = Node3D.new()
	_host.name = title
	parent.add_child(_host)
	for model: String in plants:
		_make_batch(model, Vector2i.ZERO, plants[model], null)
	_host = self

func _make_batch(model: String, tile: Vector2i, transforms: Array, land: EssenceLand) -> void:
	if model == "rock":
		_harden_rocks(transforms)
	var display := _display(model, tile, _layers[model], transforms, land)
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model in ["fern", "rock", "ivy"]:
		display.visibility_range_end = 120.0
	if model in ["flowers", "grass"]:
		display.visibility_range_end = 48.0
		display.visibility_range_end_margin = 6.0
	if _light.has(model):
		display.visibility_range_end = FAR_TREE
		var light := _display(model + "_light", tile, _light[model], transforms, land)
		light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.visibility_range_begin = FAR_TREE
		var caster := _display(model + "_shadow", tile, _light[model], transforms, null)
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

## Every rock on land you can reach stops you, in the shape you see. Pebbles
## below PEBBLE are left out, so that nobody trips over them.
func _harden_rocks(places: Array) -> void:
	var corners: PackedVector3Array = (_layers.rock as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# A rock is a large and a small boulder of as many corners each.
	var halves := []
	for half in 2:
		var known := {}
		for i in corners.size() / 2:
			known[corners[i + half * corners.size() / 2]] = true
		halves.append(PackedVector3Array(known.keys()))
	for place: Transform3D in places:
		if place.basis.y.length() * 0.75 < PEBBLE or not ValleyGround.reachable(Vector2(place.origin.x, place.origin.z)):
			continue
		for half: PackedVector3Array in halves:
			var shape := ConvexPolygonShape3D.new()
			shape.points = Transform3D(place.basis, Vector3.ZERO) * half
			WorldKit.collider(_host, shape, place.origin, WorldKit.SMALL)

func _display(title: String, tile: Vector2i, mesh: Mesh, transforms: Array, land: EssenceLand) -> MultiMeshInstance3D:
	var display := MultiMeshInstance3D.new()
	display.name = "%s_%d_%d" % [title, tile.x, tile.y]
	display.multimesh = _multimesh(mesh, transforms)
	if land != null:
		# Plants on this land wither and recover with its well.
		display.material_override = land.plant(mesh.surface_get_material(0) as ShaderMaterial)
	display.extra_cull_margin = 0.7
	_host.add_child(display)
	return display

func _multimesh(mesh: Mesh, transforms: Array) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	return batch

func _plant_gardens(buckets: Dictionary) -> void:
	var patches := [Vector2(-13.55,6.20), Vector2(-13.60,9.20), Vector2(-10.72,13.4),
		Vector2(-1.6,13.48), Vector2(1.87,10.96), Vector2(3.7,5.4), Vector2(6.7,0.2),
		Vector2(-8.1,-2.36), Vector2(-13.8,-1.7), Vector2(-5.2,-6.8), Vector2(-6.3,-17.8),
		Vector2(25.5,-1.0), Vector2(31.3,-5.7)]
	for patch: Vector2 in patches:
		if not ValleyGround.vegetation_allowed(patch, -0.6):
			continue
		for i in 12:
			var point := patch + Vector2(_random.randf_range(-1.08,1.08),_random.randf_range(-0.74,0.74))
			var factor := _random.randf_range(0.80, 1.36)
			_collect(buckets, "flowers" if i % 3 != 0 else "grass", point, Vector3.ONE * factor)
		_collect(buckets, "fern", patch, Vector3(0.98,0.78,0.88))
		_collect(buckets, "rock", patch + Vector2(0.21,-0.65), Vector3(0.68,0.52,0.55))

## Flowers have taken over the empty anchor.
func _plant_ring(buckets: Dictionary) -> void:
	var spring := ValleyBrook.spring_course(ValleyGround.isle_at(ExpansionLayout.OLD_ANCHOR))
	for i in 34:
		var point := ExpansionLayout.OLD_ANCHOR + Vector2.from_angle(i * 2.4) * (2.1 + 2.0 * sqrt(i / 34.0))
		if ValleyGround.edge_margin(point) > 0.8 and Geometry2D.get_closest_point_to_segment(point, spring[0], spring[1]).distance_to(point) > 1.1:
			_collect(buckets, "flowers" if i % 4 != 0 else "grass", point, Vector3.ONE * _random.randf_range(0.85, 1.5))
