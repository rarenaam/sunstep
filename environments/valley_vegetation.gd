class_name ValleyVegetation
extends Node3D

const WIND := preload("res://shaders/foliage.gdshader")
const CANOPY := [
	[Color("#4f8d58"), Color("#89b962")],
	[Color("#43816c"), Color("#74ab77")],
	[Color("#c37f45"), Color("#f3cb6e")],
	[Color("#c26f8a"), Color("#eeb0b8")]
]
const STYLES := ["oak", "willow", "gold", "pine", "blossom"]
const WALKABLE := ["willow", "forest", "ridge", "dawn", "anchor", "wellspring"]

var _random := RandomNumberGenerator.new()
var _solid := StandardMaterial3D.new()
var _trees: Array[Vector2] = []
var _layers: Dictionary = {}
var _shadow_layers: Dictionary = {}

func build(wellspring: EssenceLand) -> void:
	_random.seed = 572401
	_solid.vertex_color_use_as_albedo = true
	_solid.roughness = 0.96
	_layers = {
		"trunk": _tree_trunk(),
		"oak": _tree_crown(0),
		"willow": _tree_crown(1),
		"gold": _tree_crown(2),
		"pine": _pine_crown(),
		"blossom": _tree_crown(3),
		"ivy": _ivy(),
		"fern": _bush(),
		"grass": _grass(),
		"flowers": _flowers(),
		"rock": _rock()
	}

	# Light crowns that only cast shadows.
	_shadow_layers = {
		"oak": _tree_crown(0, true), "willow": _tree_crown(1, true), "gold": _tree_crown(2, true),
		"pine": _pine_crown(true), "blossom": _tree_crown(3, true)
	}

	# Trees on the distant islands reuse those light crowns as their visible shape.
	for style: String in _shadow_layers:
		_layers[style + "_far"] = _shadow_layers[style]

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
		if isle.id != "wellspring":
			_grow(buckets, isle)
	_plant_gardens(buckets)
	_plant_tree(buckets, Vector2(-20.5, -66.7), 0.88, 4)
	_plant_ring(buckets)
	_show_batches(buckets, null)

	_random.seed = 90217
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
		elif isle.id in ["dawn", "wellspring"] and attempt % 2 == 0 or attempt % 13 == 5:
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

func _collect(buckets: Dictionary, model: String, point: Vector2, size: Vector3, yaw := -10.0) -> void:
	var tile := Vector2i(floori(point.x / 25.0), floori(point.y / 25.0))
	if not buckets.has(tile):
		buckets[tile] = {}
	if not buckets[tile].has(model):
		buckets[tile][model] = []
	if yaw < -8.0:
		yaw = _random.randf_range(-PI, PI)
	if model != "grass" and model != "flowers" and model != "ivy" and ExpansionLayout.on_old_route(point):
		return
	var axes := Basis(Vector3.UP, yaw).scaled_local(size)
	var where := Vector3(point.x, ValleyGround.height(point.x,point.y) - 0.015, point.y)
	buckets[tile][model].append(Transform3D(axes, where))

func _make_batch(model: String, tile: Vector2i, transforms: Array, land: EssenceLand) -> void:
	var mesh: Mesh = _layers[model]
	var batch := _multimesh(mesh, transforms)
	var display := MultiMeshInstance3D.new()
	display.name = "%s_%d_%d" % [model, tile.x, tile.y]
	display.multimesh = batch
	if land != null:
		# Plants on this land wither and recover with its well.
		var brush := mesh.surface_get_material(0) as ShaderMaterial
		display.material_override = land.plant(brush.get_shader_parameter("amplitude") if brush != null else 0.0)
	display.extra_cull_margin = 0.36
	if model in ["flowers", "grass", "fern", "rock", "ivy"]:
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model in ["fern", "rock", "ivy"]:
		display.visibility_range_end = 120.0
	if model in ["flowers", "grass"]:
		display.visibility_range_end = 48.0
		display.visibility_range_end_margin = 6.0
	add_child(display)
	if _shadow_layers.has(model):
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var caster := MultiMeshInstance3D.new()
		caster.name = "shadow_%s_%d_%d" % [model, tile.x, tile.y]
		caster.multimesh = _multimesh(_shadow_layers[model], transforms)
		caster.extra_cull_margin = 0.36
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(caster)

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

func _brush(amplitude: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = WIND
	material.set_shader_parameter("amplitude", amplitude)
	return material

func _surface(finish: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	return surface

func _tree_trunk() -> ArrayMesh:
	var surface := _surface(_solid)
	var bark := Color("#84654a")
	var start := Vector3(0.0, -0.12, 0.0)
	var fork := Vector3(0.12, 2.20, -0.08)
	_branch(surface, start, Vector3(0.03, 1.28, 0), 0.34, 0.235, bark, 9)
	_branch(surface, Vector3(0.03, 1.12, 0), fork, 0.25, 0.19, bark, 9)
	_branch(surface, fork - Vector3.UP * 0.20, Vector3(-0.17, 4.25, 0.03), 0.19, 0.09, bark, 8)
	_branch(surface, Vector3(0.08, 1.73, 0.03), Vector3(-1.27, 3.56, 0.40), 0.16, 0.065, bark, 8)
	_branch(surface, fork, Vector3(1.45, 3.72, -0.15), 0.158, 0.059, bark, 8)
	_branch(surface, fork, Vector3(0.38, 3.52, -1.32), 0.145, 0.052, bark, 8)
	for i in 5:
		var turn := float(i) * TAU / 5.0
		var outer := Vector3(cos(turn) * 0.81, -0.08, sin(turn) * 0.81)
		_branch(surface, Vector3(0, 0.33, 0), outer, 0.17, 0.045, bark.darkened(0.14), 7)
	surface.index()
	return surface.commit()

func _tree_crown(style: int, caster := false) -> ArrayMesh:
	var surface := _surface(_brush(0.23 if style != 1 else 0.31))
	var lower: Color = CANOPY[style][0]
	var upper: Color = CANOPY[style][1]
	var groups := [
		Vector4(0.0, 4.98, -0.18, 1.75), Vector4(-1.48, 3.96, 0.32, 1.48),
		Vector4(1.30, 4.03, 0.60, 1.51), Vector4(0.49, 3.99, -1.40, 1.45),
		Vector4(-0.43, 4.56, 1.27, 1.47), Vector4(-0.93, 5.49, -0.12, 1.11),
		Vector4(1.36, 4.88, -0.35, 1.046)
	]
	for i in groups.size():
		var group: Vector4 = groups[i]
		var point := Vector3(group.x,group.y,group.z)
		var y_scale := 0.78 if style == 0 else (0.97 if style == 1 else 0.83)
		var scale_factor := Vector3(1.0, y_scale, 0.91) * group.w
		if caster:
			_lump(surface, point, scale_factor * 0.87, lower, upper, 8, 5, 1.0, 0.0)
			if style == 1 and i < 5:
				_lump(surface, point + Vector3(group.x * 0.15, -0.84, 0.15), scale_factor * Vector3(0.49,0.84,0.54),
					lower, upper, 7, 4, 1.0, 0.0)
			continue
		_lump(surface, point, scale_factor, lower, upper.lightened(i * 0.012), 12, 8, 1.0, 0.10)
		if style == 1 and i < 5:
			_lump(surface, point + Vector3(group.x * 0.15, -0.84, 0.15), scale_factor * Vector3(0.56,0.96,0.62),
				lower.darkened(0.065), upper, 10, 7, 1.0, 0.09)
	surface.index()
	return surface.commit()

func _pine_crown(caster := false) -> ArrayMesh:
	var surface := _surface(_brush(0.17))
	for row in 5:
		var radius := 1.86 - row * 0.28
		var y := 2.78 + row * .68
		var bottom := Color("#345f58").lerp(Color("#507a5a"), row * 0.13)
		var top := Color("#689e69").lerp(Color("#89b575"), row * 0.15)
		_lump(surface,Vector3(.08*sin(row*.55),y,0),Vector3(radius,.94,radius*.91) * (0.88 if caster else 1.0),
			bottom,top,8 if caster else 10,5 if caster else 7,0.92,0.0 if caster else 0.089)
	surface.index()
	return surface.commit()

func _bush() -> ArrayMesh:
	var surface := _surface(_brush(0.092))
	for i in 5:
		var turn := float(i) * TAU / 5.0
		var point := Vector3(0.31 * cos(turn), 0.40 + (i % 3) * 0.058, 0.27 * sin(turn))
		_lump(surface, point, Vector3(0.43,0.49,0.37), Color("#4c7f5e"), Color("#91b967"), 9, 5, 0.9, 0.10)
	_lump(surface, Vector3(0.02,0.66,-0.045),Vector3(0.42,0.42,0.35),
		Color("#5f9362"),Color("#a3c879"),9,5,0.82,0.10)
	surface.index()
	return surface.commit()

func _rock() -> ArrayMesh:
	var surface := _surface(_solid)
	_lump(surface, Vector3(0,0.26,0), Vector3(0.72,0.49,0.50),
		Color("#83897f"), Color("#b3ad9d"), 9, 5, 1.0, 0.20)
	_lump(surface, Vector3(-0.47,0.13,0.26), Vector3(0.37,0.29,0.33),
		Color("#828b7f"), Color("#b5ae9c"), 8, 5, 1.0, 0.17)
	surface.index()
	return surface.commit()

func _grass() -> ArrayMesh:
	var surface := _surface(_brush(0.115))
	for i in 8:
		var angle := i * TAU / 8.0
		var along := Vector3(cos(angle), 0, sin(angle))
		var across := Vector3(-sin(angle), 0, cos(angle))
		var base := along * _random.randf_range(0.02,0.16)
		var h := _random.randf_range(0.18,0.43)
		var mid := base + Vector3.UP * h * 0.61 + along * 0.040
		var tip := base + Vector3.UP * h + along * 0.11
		var root := Color("#5b995f")
		var middle := Color("#8ab764")
		var end := Color("#a3c575")
		root.a = 0.0
		middle.a = 0.45
		end.a = 1.0
		var normals := (along + Vector3.UP * 0.30).normalized()
		_triangle(surface, [base - across * 0.042, mid - across * 0.029, base + across * 0.042], [root,middle,root], normals)
		_triangle(surface, [base + across * 0.042, mid - across * 0.029, mid + across * 0.029], [root,middle,middle], normals)
		_triangle(surface, [mid - across * 0.029, tip, mid + across * 0.029], [middle,end,middle], normals)
	surface.index()
	return surface.commit()

## Strands that hang over the edge. Local +Z points away from the island.
func _ivy() -> ArrayMesh:
	var surface := _surface(_brush(0.10))
	for i in 7:
		var x := (i - 3) * 0.27 + _random.randf_range(-0.08, 0.08)
		var length := _random.randf_range(0.8, 2.5)
		var width := _random.randf_range(0.13, 0.22)
		var previous := Vector3(x, 0.06, -0.12)
		for part in range(1, 5):
			var t := part / 4.0
			var next := Vector3(x + sin(t * 4.0 + i) * 0.10, 0.10 - length * t, 0.20 + 0.10 * sin(t * PI))
			var tone := Color("#86b85c").lerp(Color("#4b8a5c"), t)
			tone.a = t
			var half := Vector3(width * (1.0 - t * 0.75), 0, 0)
			var wide := Vector3(width * (1.0 - (t - 0.25) * 0.75), 0, 0)
			_triangle(surface, [previous - wide, next - half, previous + wide], [tone, tone, tone], Vector3(0, 0.5, 0.86))
			_triangle(surface, [previous + wide, next - half, next + half], [tone, tone, tone], Vector3(0, 0.5, 0.86))
			previous = next
	surface.index()
	return surface.commit()

func _flowers() -> ArrayMesh:
	var surface := _surface(_brush(0.085))
	var shades := [Color("#ee998e"),Color("#fff0be"), Color("#b5a3dd"), Color("#f3c35f")]
	for i in 4:
		var turn := i * TAU / 4.0
		var base := Vector3(cos(turn)*0.14, 0, sin(turn)*0.14)
		var peak := base + Vector3(cos(turn)*0.083, 0.20 + i*0.061, sin(turn)*0.082)
		_branch(surface, base, peak, 0.013, 0.009, Color("#5c8b58"), 4, 0.64)
		_lump(surface, base.lerp(peak,0.56)+Vector3(0.043,0,0),Vector3(0.076,0.018,0.027),
			Color("#629655"),Color("#8cb966"),6,4,0.38,0.0)
		for petal in 5:
			var angle := petal * TAU / 5.0
			var dot := peak + Vector3(cos(angle)*0.046, 0.012 * sin(angle), sin(angle)*0.044)
			_lump(surface,dot,Vector3(0.045,0.022,0.045),shades[i].darkened(0.13),shades[i],5,3,0.86,0.02)
		_lump(surface,peak + Vector3.UP*0.023, Vector3(0.031,0.024,0.031),Color("#c48f45"),
			Color("#f9d477"),6,3,0.92,0.0)
	surface.index()
	return surface.commit()

func _lump(surface: SurfaceTool, center: Vector3, size: Vector3, lower: Color, upper: Color,
		slices: int, stacks: int, weight: float, irregularity: float) -> void:
	var positions := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	for row in stacks + 1:
		var polar := clampf(float(row) / stacks, 0.003, 0.997) * PI
		for i in slices:
			var azimuth := i * TAU / slices
			var normal := Vector3(sin(polar)*cos(azimuth),cos(polar),sin(polar)*sin(azimuth))
			var wobble := 1.0 + _random.randf_range(-irregularity, irregularity)
			positions.push_back(center + normal * size * wobble)
			normals.push_back((normal / size).normalized())
			var tint := lower.lerp(upper, smoothstep(-0.75, 0.96, normal.y + _random.randf_range(-0.11, 0.11)))
			tint.a = weight * lerpf(0.48, 1.0, (normal.y + 1.0) * 0.5)
			colors.push_back(tint)
	for row in stacks:
		for i in slices:
			var a := row * slices + i
			var b := row * slices + (i + 1) % slices
			for vertex: int in [a,a+slices,b,b,a+slices,b+slices]:
				surface.set_color(colors[vertex])
				surface.set_normal(normals[vertex])
				surface.add_vertex(positions[vertex])

func _branch(surface: SurfaceTool, a: Vector3, b: Vector3, base: float, tip: float,
		tone: Color, sides: int, weight := 0.0) -> void:
	var axis := (b - a).normalized()
	var ref := Vector3.FORWARD if absf(axis.z) < 0.9 else Vector3.RIGHT
	var tan := axis.cross(ref).normalized()
	var bitan := axis.cross(tan)
	for i in sides:
		var angle := i * TAU / sides
		var next := (i + 1) * TAU / sides
		var normal := tan * cos(angle) + bitan * sin(angle)
		var alternate := tan * cos(next) + bitan * sin(next)
		var tint := tone.lightened(0.11 * sin(angle) + 0.03)
		tint.a = weight
		_triangle(surface,[a + normal*base,b + normal*tip,a + alternate*base],[tint,tint,tint],(normal+alternate).normalized())
		_triangle(surface,[a + alternate*base,b + normal*tip,b + alternate*tip],[tint,tint,tint],(normal+alternate).normalized())

func _triangle(surface: SurfaceTool, positions: Array, tints: Array, normal: Vector3) -> void:
	for i in 3:
		surface.set_color(tints[i])
		surface.set_normal(normal)
		surface.add_vertex(positions[i])
