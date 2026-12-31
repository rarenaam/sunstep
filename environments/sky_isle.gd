class_name SkyIsle
extends RefCounted
## One floating island: a hand-shaped outline, a walkable grid on top and a
## faceted rock underside. Heights come from ValleyGround.

const SEGMENTS := 256
const SNAP := 0.28
const TILE := 24.0
const SOIL := Color("#8d6247")
const STRATA := [Color("#a5745a"), Color("#9c8a8c"), Color("#8a839a"), Color("#767a9b"), Color("#66749d"), Color("#6681ad")]
## Inset towards the center and depth of each underside ring.
const PROFILE := [Vector2(-0.006, 0.030), Vector2(0.035, 0.105), Vector2(0.030, 0.200), Vector2(0.170, 0.360),
	Vector2(0.390, 0.560), Vector2(0.640, 0.780), Vector2(0.960, 1.0)]

var id := ""
var center := Vector2.ZERO
var lift := 0.0
var depth := 20.0
var cell := 1.0
var reach := 0.0
## The grid behind the top: how many points a side, where it starts, and for each
## point its place, its green and what covers it (see ValleyGround.cover_on).
var columns := 0
var corner := Vector2.ZERO
var heights := PackedVector3Array()
var greens := PackedColorArray()
var cover := PackedColorArray()
## Only for land that a mission made up: the way across it, hills as x, z,
## radius and height, and its two greens.
var track := PackedVector2Array()
var hills: Array[Vector4] = []
var greenery := PackedColorArray()
var _rim := PackedFloat32Array()
var _phase := 0.0

func _init(name: String, at: Vector2, outline: Array, base_lift: float, thickness: float, spacing := 1.0, ragged := 1.0) -> void:
	id = name
	center = at
	lift = base_lift
	depth = thickness
	cell = spacing
	var seen := Drift.from_bay(at) if name == Drift.ID else at
	_phase = fposmod(seen.x * 0.37 + seen.y * 0.71, TAU)
	var count := outline.size()
	for i in SEGMENTS:
		var turn := float(i) / SEGMENTS
		var u := turn * count
		var k := floori(u)
		var radius := cubic_interpolate(outline[k % count], outline[(k + 1) % count],
			outline[(k + count - 1) % count], outline[(k + 2) % count], u - k)
		# Coves and headlands. Whole numbers of waves keep the outline closed.
		var angle := turn * TAU
		radius *= 1.0 + ragged * (0.021 * sin(angle * 9.0 + _phase) + 0.013 * sin(angle * 17.0 - _phase * 2.0))
		_rim.push_back(radius)
		reach = maxf(reach, radius)

func rim(angle: float) -> float:
	var u := fposmod(angle / TAU, 1.0) * SEGMENTS
	var k := int(u) % SEGMENTS
	return lerpf(_rim[k], _rim[(k + 1) % SEGMENTS], u - floorf(u))

## Meters from the edge: positive on land, negative over the clouds.
func margin(point: Vector2) -> float:
	var offset := point - center
	var distance := offset.length()
	if distance > reach + 60.0:
		return reach - distance
	return rim(offset.angle()) - distance

func edge_point(angle: float, inset := 0.0) -> Vector2:
	return center + Vector2.from_angle(angle) * (rim(angle) - inset)

func build(parent: Node3D, finish: Material) -> void:
	columns = ceili(reach * 2.0 / cell) + 3
	corner = center - Vector2.ONE * (columns - 1) * cell * 0.5
	var points := PackedVector3Array()
	var tints := PackedColorArray()
	var land := PackedByteArray()
	points.resize(columns * columns)
	tints.resize(columns * columns)
	land.resize(columns * columns)
	for i in columns * columns:
		var point := corner + Vector2(i % columns, i / columns) * cell
		land[i] = 1 if margin(point) > SNAP else 0
		points[i] = Vector3(point.x, 0.0, point.y)

	var indices := PackedInt32Array()
	var used := PackedByteArray()
	used.resize(columns * columns)
	var border := {}
	for row in columns - 1:
		for column in columns - 1:
			var a := row * columns + column
			var b := a + 1
			var c := a + columns
			var d := c + 1
			var inside := land[a] + land[b] + land[c] + land[d]
			if inside == 0:
				continue
			for index in [a, b, c, b, d, c]:
				indices.push_back(index)
				used[index] = 1
			if inside == 4:
				continue
			for edge: Vector2i in [Vector2i(a, b), Vector2i(c, a), Vector2i(b, d), Vector2i(d, c)]:
				if land[edge.x] == 1 or land[edge.y] == 1:
					continue
				if border.has(Vector2i(edge.y, edge.x)):
					border.erase(Vector2i(edge.y, edge.x))
				else:
					border[edge] = true
	cover.resize(columns * columns)
	for i in points.size():
		if used[i] == 0:
			cover[i] = Color(ValleyGround.FAR_OFF, ValleyGround.FAR_OFF, -1.0, 0.0)
			continue
		var point := Vector2(points[i].x, points[i].z)
		if land[i] == 0:
			point = edge_point((point - center).angle())
		points[i] = Vector3(point.x, ValleyGround.height_on(self, point.x, point.y), point.y)
		tints[i] = ValleyGround.tint_on(self, point.x, point.y)
		cover[i] = ValleyGround.cover_on(self, point.x, point.y)
	heights = points
	greens = tints
	var land_uv := PackedVector2Array()
	var edge_uv := PackedVector2Array()
	for about in cover:
		land_uv.push_back(Vector2(about.r, about.g))
		edge_uv.push_back(Vector2(about.b, about.a))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = tints
	arrays[Mesh.ARRAY_TEX_UV] = land_uv
	arrays[Mesh.ARRAY_TEX_UV2] = edge_uv
	arrays[Mesh.ARRAY_INDEX] = indices
	var top := SurfaceTool.new()
	top.create_from_arrays(arrays)
	top.generate_normals()
	var mesh := top.commit()
	var under := SurfaceTool.new()
	under.begin(Mesh.PRIMITIVE_TRIANGLES)
	for edge: Vector2i in border:
		_underside(under, points[edge.x], points[edge.y])
	under.commit(mesh)
	var ground := Node3D.new()
	ground.name = "Isle_" + id
	parent.add_child(ground)
	WorldKit.collider(ground, mesh.create_trimesh_shape())
	_show(ground, mesh, finish)

## Draws the island in tiles, so each tile only deals with the lamps nearby.
## Normals come from the whole island and join without seams.
func _show(parent: Node3D, whole: ArrayMesh, finish: Material) -> void:
	var tiles := {}
	for part in 2:
		var shape := whole.surface_get_arrays(part)
		var vertices: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
		var tints: PackedColorArray = shape[Mesh.ARRAY_COLOR]
		var indices: PackedInt32Array = shape[Mesh.ARRAY_INDEX] if part == 0 else PackedInt32Array(range(vertices.size()))
		var land_uv := PackedVector2Array()
		var edge_uv := PackedVector2Array()
		if part == 0:
			land_uv = shape[Mesh.ARRAY_TEX_UV]
			edge_uv = shape[Mesh.ARRAY_TEX_UV2]
		for i in range(0, indices.size(), 3):
			var at := vertices[indices[i]]
			var key := Vector2i(floori((at.x - center.x) / TILE + 0.5), floori((at.z - center.y) / TILE + 0.5))
			if not tiles.has(key):
				tiles[key] = {"vertices": PackedVector3Array(), "normals": PackedVector3Array(), "tints": PackedColorArray(),
					"cover": PackedVector2Array(), "edge": PackedVector2Array(), "indices": PackedInt32Array(), "known": {}}
			var tile: Dictionary = tiles[key]
			for k in 3:
				var index := indices[i + k]
				var name := index if part == 0 else -1 - index
				if not tile.known.has(name):
					tile.known[name] = tile.vertices.size()
					tile.vertices.push_back(vertices[index])
					tile.normals.push_back(normals[index])
					tile.tints.push_back(tints[index])
					tile.cover.push_back(land_uv[index] if part == 0 else Vector2.ONE * ValleyGround.FAR_OFF)
					tile.edge.push_back(edge_uv[index] if part == 0 else Vector2.ZERO)
				tile.indices.push_back(tile.known[name])
	for key: Vector2i in tiles:
		var tile: Dictionary = tiles[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = tile.vertices
		arrays[Mesh.ARRAY_NORMAL] = tile.normals
		arrays[Mesh.ARRAY_COLOR] = tile.tints
		arrays[Mesh.ARRAY_TEX_UV] = tile.cover
		arrays[Mesh.ARRAY_TEX_UV2] = tile.edge
		arrays[Mesh.ARRAY_INDEX] = tile.indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, finish)
		var display := MeshInstance3D.new()
		display.name = "Ground_%d_%d" % [key.x, key.y]
		display.mesh = mesh
		# No slope in reach of the sun is steep enough to need self-shadowing.
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(display)

func _underside(surface: SurfaceTool, a: Vector3, b: Vector3) -> void:
	var previous := [a, b]
	for ring in PROFILE.size():
		var next := [_hang(a, ring), _hang(b, ring)]
		for face: Array in [[previous[1], previous[0], next[0]], [previous[1], next[0], next[1]]]:
			var normal := Plane(face[0], face[1], face[2]).normal
			for point: Vector3 in face:
				var tone := STRATA[mini(ring, STRATA.size() - 1)] as Color
				if ring == 0:
					tone = SOIL
				# Alpha 0 tells the ground shader that this is bare rock in this tone.
				surface.set_color(Color(tone, 0.0))
				surface.set_normal(normal)
				surface.add_vertex(point)
		previous = next

func _hang(top: Vector3, ring: int) -> Vector3:
	var settle := minf(1.0, ring / 3.0)
	var angle := (Vector2(top.x, top.z) - center).angle()
	# Below the soil the rock breaks into broad flat faces: straight chords
	# between a limited number of ribs.
	var ribs := 14.0 + roundf(reach * 0.62)
	var u := fposmod(angle / TAU, 1.0) * ribs
	var a := floorf(u)
	var rock := _rib(a / ribs * TAU, ring).lerp(_rib((a + 1.0) / ribs * TAU, ring), u - a)
	var soft := Vector3(lerpf(top.x, center.x, PROFILE[ring].x), top.y - depth * PROFILE[ring].y, lerpf(top.z, center.y, PROFILE[ring].x))
	return soft.lerp(rock, settle)

func _rib(angle: float, ring: int) -> Vector3:
	var shape: Vector2 = PROFILE[ring]
	var rough := sin(angle * 23.0 + ring * 2.1 + _phase) * 0.6 + sin(angle * 41.0 - ring * 1.3) * 0.4
	var inset := clampf(shape.x + rough * 0.05, -0.02, 0.985)
	var plan := center + Vector2.from_angle(angle) * rim(angle) * (1.0 - inset)
	var spikes := 1.0 + 0.24 * sin(angle * 7.0 + _phase) + 0.13 * sin(angle * 13.0 - _phase) + rough * 0.10
	return Vector3(plan.x, lift - 0.5 - depth * shape.y * spikes, plan.y)
