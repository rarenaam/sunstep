class_name Trailworks
extends Node3D

const STONE := [Color("#878880", Surfaces.STONE), Color("#9c9280", Surfaces.STONE), Color("#aa9c86", Surfaces.STONE), Color("#8f9288", Surfaces.STONE), Color("#9da094", Surfaces.STONE)]
const CAP := Color("#c4b08c", Surfaces.STONE)
const WOOD := Color("#765849", Surfaces.WOOD)
const DARK_WOOD := Color("#5b4a3c", Surfaces.WOOD)
const PALE_WOOD := Color("#a78055", Surfaces.WOOD)
const INK := Color("#284e46")
const CORAL := Color("#d97958")
const TEAL := Color("#56a795")
const GOLD := Color("#e9b262")
const AWNING := [Color("#3f8f86", Surfaces.CLOTH), Color("#e6ddc6", Surfaces.CLOTH)]
const FLAME := Color("#ffc46b", Surfaces.LAMP)
const MARKER := preload("res://scenes/trail_marker.tscn")
const CLOTH := preload("res://shaders/bunting.gdshader")

var _cloth_materials: Dictionary = {}
var _flag_mesh: ArrayMesh

func build() -> void:
	_bridge()
	_plaza()
	_post_sign("CASCADE HIGHLAND", "UP THE GREEN RAMP", Vector2(-15.7, -5.4), -0.10, TEAL, 2.40)
	_post_sign("SKY BRIDGE", "JUNIPER WALK", Vector2(-19.4, -0.3), 0.45, GOLD, 1.85)
	_post_sign("STONEBRIDGE", "OVER THE BROOK", Vector2(4.0, -0.3), -0.18, TEAL, 2.05)
	_post_sign("EAST MEADOW", "LOOP TRAIL", Vector2(29, -7.5), 0.1, GOLD, 2.10)
	_post_sign("CLOUD EDGE", "MIND YOUR STEP", Vector2(-10.6, 31.0), PI, CORAL, 1.95)
	_fence_run(Vector2(-16.5, 8.3), Vector2(-21.4, 9.0), 3)
	_fence_run(Vector2(5.8, 18.6), Vector2(8.7, 11.6), 3)
	_fence_run(Vector2(29, -7.4), Vector2(34.0, -10.0), 3)
	# The path runs out between these two, towards the stones of chapter VI.
	_rim_fence("willow", 122.0, 124.7)
	_rim_fence("willow", 130.0, 138.0)
	_rim_fence("willow", 262.0, 268.0)
	_rim_fence("dawn", 82.0, 89.0)
	_rim_fence("dawn", 96.0, 104.0)
	_rim_fence("gale", 40.0, 66.0)
	_post_sign("GALE MEADOW", "WALLS AND HIGH ROUTE", Vector2(-114.6, 64.3), PI + 0.25, GOLD, 2.05)
	_rim_fence("ridge", 200.0, 250.0)
	_overlook()
	_viewpoint()

func _post_sign(title: String, subtitle: String, point: Vector2, yaw: float, tint: Color, width: float) -> void:
	var signpost := MARKER.instantiate() as TrailMarker
	signpost.title = title
	signpost.subtitle = subtitle
	signpost.width = width
	signpost.accent = tint
	signpost.position = Vector3(point.x, ValleyGround.height(point.x, point.y), point.y)
	signpost.rotation.y = yaw
	add_child(signpost)

func _bridge() -> void:
	var z := ValleyGround.BRIDGE_Z
	var center := ValleyGround.river_center(z)
	var deck := Node3D.new()
	deck.name = "Stonebridge"
	deck.position = Vector3(center, 0.0, z)
	add_child(deck)
	var crossing := SurfaceTool.new()
	crossing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for segment in 31:
		var x := -9.60 + segment * 0.64
		var y := _arch_height(x)
		for side in [-1, 1]:
			crossing.add_vertex(Vector3(x, y, 2.10 * side))
	for segment in 30:
		var first := segment * 2
		for i in [first, first + 2, first + 1, first + 1, first + 2, first + 3]:
			crossing.add_index(i)
	WorldKit.collider(deck, crossing.commit().create_trimesh_shape())

	for segment in 30:
		var x := -9.28 + segment * 0.64
		var y := _arch_height(x)
		var slope := atan2(_arch_height(x + 0.32) - _arch_height(x - 0.32), 0.64)
		for tile in 5:
			var dz := (tile - 2) * 0.80
			var slab := WorldKit.block(deck, Vector3(x, y - 0.145, dz),
				Vector3(0.617, 0.25, 0.775), STONE[(tile * 3 + segment) % STONE.size()], 0.055)
			slab.rotation.z = slope
		if absf(x) > 8.35:
			continue
		for side in [-1, 1]:
			var dz := 2.10 * float(side)
			var parapet := WorldKit.block(deck, Vector3(x, y + 0.17, dz), Vector3(0.627, 0.48, 0.36),
				STONE[(segment + 2) % STONE.size()], 0.065, segment % 2 == 0)
			parapet.rotation.z = slope
			if segment % 2 == 0:
				var wide_wall := BoxShape3D.new()
				wide_wall.size = Vector3(1.27, 0.46, 0.36)
				var wall: CollisionShape3D = parapet.get_child(0).get_child(0)
				wall.shape = wide_wall
				wall.position.x = 0.31
			var cap := WorldKit.block(deck, Vector3(x, y + 0.43, dz),
				Vector3(0.628, 0.16, 0.49), CAP, 0.068)
			cap.rotation.z = slope
			var intrados := -1.27 + pow(maxf(0.0, 1.0 - (x / 8.0) ** 2), 0.73) * 2.50
			var depth := maxf(0.27, y - intrados)
			WorldKit.block(deck, Vector3(x, y - depth * 0.5 - 0.02, dz), Vector3(0.621, depth, 0.48),
				STONE[(segment * 3 + side + 5) % STONE.size()], 0.055, true)
			if absf(x) < 7.25:
				var line := WorldKit.block(deck, Vector3(x, intrados + 0.10, dz + side * 0.095),
					Vector3(0.615, 0.24, 0.50), CAP, 0.058)
				line.rotation.z = slope

	for bank in [-1, 1]:
		for side in [-1, 1]:
			var foot := Vector3(bank * 8.60, _arch_height(bank * 8.60), side * 2.10)
			WorldKit.block(deck, foot + Vector3.UP * 0.13, Vector3(0.64, 1.43, 0.65), STONE[1], 0.08, true)
			WorldKit.block(deck, foot + Vector3.UP * 0.87, Vector3(0.76, 0.19, 0.77), CAP, 0.09)
			WorldKit.block(deck, foot + Vector3.UP * 1.035, Vector3(0.27, 0.18, 0.30), FLAME, 0.057)
			Lamplight.hang(deck, foot + Vector3.UP * 1.12, 1.6, 6.0, 0.62)
			WorldKit.block(deck, foot + Vector3.UP * 1.14, Vector3(0.35, 0.10, 0.38), DARK_WOOD, 0.035)

func _arch_height(x: float) -> float:
	var t := clampf((x + 9.60) / 19.2, 0.0, 1.0)
	return 0.25 + pow(maxf(0.0, sin(t * PI)), 1.20) * 1.64

func _plaza() -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 734
	var center := ValleyGround.PLAZA
	for i in 30:
		var angle := i * TAU / 30.0
		var point := center + Vector2(cos(angle), sin(angle)) * 5.05
		if ValleyGround.trail_distance(point) < 1.15:
			continue
		var flagstone := WorldKit.block(self, Vector3(point.x, ValleyGround.height(point.x,point.y),point.y),
			Vector3(0.82, 0.14, 0.44), STONE[i % STONE.size()], 0.065)
		flagstone.rotation.y = -angle + PI * 0.5
	_plaza_inlay(center)

	var kiosk := Node3D.new()
	kiosk.name = "Trail supply stall"
	kiosk.position = Vector3(0.47, 0.28, 4.85)
	kiosk.rotation.y = -0.28
	add_child(kiosk)
	WorldKit.block(kiosk, Vector3(0, 0.31, 0.13), Vector3(2.44, 0.65, 1.04), WOOD, 0.085, true)
	WorldKit.block(kiosk, Vector3(0, 0.655, 0.13), Vector3(2.60, 0.18, 1.12), CAP, 0.065)
	for x in [-1.17, 1.17]:
		for z in [-0.48, 0.53]:
			WorldKit.firm(WorldKit.block(kiosk, Vector3(x, 1.13, z), Vector3(0.16, 2.30, 0.16), DARK_WOOD, 0.035))
	for strip in 8:
		var x := (strip - 3.5) * 0.37
		var canopy := WorldKit.block(kiosk, Vector3(x, 2.33, 0.13), Vector3(0.366, 0.115, 1.78),
			AWNING[strip % 2], 0.048)
		canopy.rotation.x = 0.20
		WorldKit.block(kiosk, Vector3(x, 2.075, 0.99), Vector3(0.365, 0.263, 0.075),
			AWNING[strip % 2], 0.037)
	var shade := BoxShape3D.new()
	shade.size = Vector3(2.96, 0.115, 1.78)
	WorldKit.collider(kiosk, shade, Vector3(0, 2.33, 0.13)).rotation.x = 0.20
	WorldKit.block(kiosk, Vector3(0, 1.81, 0.92), Vector3(1.71, 0.31, 0.09), INK, 0.057)
	WorldKit.text_plate(kiosk, "TRAIL SUPPLY", Vector3(0, 1.82, 0.978), 48, 0.0037, CAP)
	for i in 6:
		var crate := WorldKit.block(kiosk, Vector3(-0.88 + i * 0.35, 0.82, random.randf_range(-0.21, 0.28)),
			Vector3(0.28, 0.18, 0.29), [PALE_WOOD, CORAL, TEAL][i % 3], 0.034)
		crate.rotation.y = random.randf_range(-0.16, 0.16)
		WorldKit.firm(crate)
	for pole: Vector2 in [Vector2(-12.1, 8.0), Vector2(-13.7, 2.6)]:
		var foot := Vector3(pole.x, ValleyGround.height(pole.x, pole.y), pole.y)
		WorldKit.beam(self, foot, foot + Vector3.UP * 3.2, 0.15, 0.15, WOOD, true)
	_world_bunting(Vector3(-12.1, 3.25, 8.0), Vector3(-13.7, 3.25, 2.6), 9)

func _plaza_inlay(center: Vector2) -> void:
	for i in 18:
		var angle := i * TAU / 18.0
		var point := center + Vector2(cos(angle), sin(angle)) * 1.73
		var tone := CAP if i % 3 != 0 else Color("#a58d68", Surfaces.STONE)
		var stone := WorldKit.block(self, Vector3(point.x, ValleyGround.height(point.x, point.y) + 0.007, point.y),
			Vector3(0.52, 0.055, 0.19), tone, 0.024)
		stone.rotation.y = -angle + PI * 0.5
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _fence_run(a: Vector2, b: Vector2, bays: int) -> void:
	var previous := Vector3.ZERO
	for index in bays + 1:
		var at := a.lerp(b, float(index) / bays)
		var post := Vector3(at.x, ValleyGround.height(at.x, at.y), at.y)
		WorldKit.firm(WorldKit.block(self, post + Vector3.UP * 0.42, Vector3(0.21, 0.96, 0.22), WOOD, 0.047))
		WorldKit.block(self, post + Vector3.UP * 0.93, Vector3(0.29, 0.13, 0.30), PALE_WOOD, 0.045)
		if index > 0:
			for height in [0.35, 0.70]:
				WorldKit.firm(WorldKit.beam(self, previous + Vector3.UP * height, post + Vector3.UP * height,
					0.115, 0.14, PALE_WOOD))
		previous = post

## A fence that follows the cliff edge of an island. Angles in degrees.
func _rim_fence(id: String, from: float, to: float) -> void:
	for isle in ValleyGround.isles():
		if isle.id == id:
			var bays := maxi(1, roundi(deg_to_rad(to - from) * isle.rim(deg_to_rad(from)) / 2.1))
			for i in bays:
				_fence_run(isle.edge_point(deg_to_rad(lerpf(from, to, float(i) / bays)), 1.0),
					isle.edge_point(deg_to_rad(lerpf(from, to, float(i + 1) / bays)), 1.0), 1)

func _overlook() -> void:
	var center := Vector3(-46.5, ValleyGround.height(-46.5, -46.0), -46.0)
	WorldKit.block(self, center + Vector3(0, 0.25, 0.0), Vector3(5.5, 0.65, 3.7), STONE[0], 0.18, true)
	WorldKit.block(self, center + Vector3(0, 0.59, 0.0), Vector3(5.65, 0.22, 3.8), CAP, 0.11, true)
	for side in [-1, 1]:
		var a := center + Vector3(2.05 * side, 0.52, -0.65)
		WorldKit.beam(self, a, a + Vector3.UP * 4.26, 0.42, 0.47, WOOD, true)
		WorldKit.block(self, a + Vector3.UP * 4.20, Vector3(0.67, 0.22, 0.67), GOLD, 0.07)
	WorldKit.block(self, center + Vector3(0, 4.68, -0.65), Vector3(4.75, 0.48, 0.44), INK, 0.08, true)
	WorldKit.text_plate(self, "SUN RIDGE", center + Vector3(0, 4.69, -0.407), 64, 0.0056, CAP)
	_world_bunting(center + Vector3(-1.9, 4.05, -0.60), center + Vector3(1.9, 4.05, -0.60), 8)

## A bench at the far end of the East Meadow, where Wellspring can be seen.
func _viewpoint() -> void:
	var at := ExpansionLayout.VIEWPOINT
	var ground := Vector3(at.x, ValleyGround.height(at.x, at.y), at.y)
	var toward := ValleyGround.WELL - at
	var bench := Node3D.new()
	bench.name = "Viewpoint"
	bench.position = ground
	bench.rotation.y = atan2(-toward.x, -toward.y)
	add_child(bench)
	for side in [-1, 1]:
		WorldKit.firm(WorldKit.block(bench, Vector3(side * 0.72, 0.20, 0.0), Vector3(0.26, 0.46, 0.44), STONE[1], 0.06))
	WorldKit.block(bench, Vector3(0, 0.47, 0), Vector3(1.95, 0.11, 0.52), PALE_WOOD, 0.04, true)
	WorldKit.firm(WorldKit.block(bench, Vector3(0, 0.83, 0.25), Vector3(1.95, 0.30, 0.09), WOOD, 0.035))
	for side in [-1, 1]:
		WorldKit.block(bench, Vector3(side * 0.80, 0.68, 0.24), Vector3(0.10, 0.52, 0.10), DARK_WOOD, 0.02)
	var post := Vector3(1.75, 0.0, 0.2)
	WorldKit.firm(WorldKit.block(bench, post + Vector3.UP * 0.95, Vector3(0.12, 1.95, 0.12), DARK_WOOD, 0.025))
	WorldKit.block(bench, post + Vector3.UP * 2.02, Vector3(0.235, 0.31, 0.235), FLAME, 0.018)
	WorldKit.block(bench, post + Vector3.UP * 2.22, Vector3(0.33, 0.10, 0.33), DARK_WOOD, 0.03)
	Lamplight.hang(bench, post + Vector3.UP * 2.02, 2.6, 8.0)

func _world_bunting(a: Vector3, b: Vector3, amount: int) -> void:
	var previous := a
	for i in amount + 1:
		var t := float(i) / amount
		var point := a.lerp(b, t) - Vector3.UP * (sin(t * PI) * 0.31)
		if i > 0:
			WorldKit.beam(self, previous, point, 0.034, 0.034, DARK_WOOD)
			var flag := MeshInstance3D.new()
			flag.mesh = _pennant()
			flag.material_override = _flag_material([CORAL, GOLD, TEAL][i % 3])
			flag.position = (previous + point) * 0.5 + Vector3.DOWN * 0.025
			flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(flag)
		previous = point

func _pennant() -> ArrayMesh:
	if _flag_mesh != null:
		return _flag_mesh
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts := [Vector3(-0.17, 0, 0), Vector3(0, -0.33, 0), Vector3(0.17, 0, 0)]
	var uvs := [Vector2(0, 0), Vector2(0.5, 1), Vector2(1, 0)]
	for i in 3:
		surface.set_normal(Vector3.BACK)
		surface.set_uv(uvs[i])
		surface.add_vertex(verts[i])
	_flag_mesh = surface.commit()
	return _flag_mesh

func _flag_material(tint: Color) -> ShaderMaterial:
	if not _cloth_materials.has(tint):
		var material := Surfaces.finish(CLOTH)
		material.set_shader_parameter("cloth", tint)
		_cloth_materials[tint] = material
	return _cloth_materials[tint]
