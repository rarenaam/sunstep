class_name WorldKit
extends RefCounted
## Building blocks for everything on the islands. Pieces are placed one by one
## and then baked into a few large meshes with one shared material.

## The collision layer of rocks, railings, posts and signs. They stop whoever
## walks into them and can be vaulted, but the camera looks past them.
const SMALL := 32
## Where baked pieces stand and how large they are, for the grass around them.
static var footprints: Array = []
static var _blocks: Dictionary = {}

static func block(parent: Node3D, at: Vector3, size: Vector3, tint: Color,
		bevel := 0.06, solid := false) -> MeshInstance3D:
	var next := piece(parent, beveled_mesh(size, bevel, Surfaces.upright(tint)), at, tint)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		collider(next, shape)
	return next

## Makes a small piece solid, in the shape you see.
static func firm(target: MeshInstance3D) -> MeshInstance3D:
	var bounds := target.mesh.get_aabb()
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	collider(target, shape, bounds.get_center(), SMALL)
	return target

## Any mesh with UV in meters. It shows once it has been baked.
static func piece(parent: Node3D, mesh: Mesh, at: Vector3, tint: Color) -> MeshInstance3D:
	var next := MeshInstance3D.new()
	next.mesh = mesh
	next.set_meta(&"tint", tint)
	next.position = at
	parent.add_child(next)
	return next

## A patch of moss with a ragged edge. It lies on a flat top and has no shadow.
static func moss(parent: Node3D, at: Vector3, size: Vector2, thickness := 0.035) -> MeshInstance3D:
	const RIM := 18
	var seed_value := hash(at.snappedf(0.01))
	var corners := PackedVector3Array()
	var rings := []
	for ring in 3:
		var points := PackedVector3Array()
		for i in RIM:
			var turn := i * TAU / RIM
			var ragged := 0.78 + 0.13 * sin(turn * 3.0 + seed_value % 7) + 0.09 * sin(turn * 7.0 + seed_value % 11)
			var out: float = [1.0, 0.86, 0.45][ring]
			points.push_back(Vector3(cos(turn) * size.x * 0.5 * ragged * out, thickness * [0.0, 0.72, 1.0][ring], sin(turn) * size.y * 0.5 * ragged * out))
		rings.append(points)
	for i in RIM:
		var next := (i + 1) % RIM
		for ring in 2:
			corners.append_array([rings[ring][i], rings[ring][next], rings[ring + 1][i], rings[ring][next], rings[ring + 1][next], rings[ring + 1][i]])
		corners.append_array([rings[2][i], rings[2][next], Vector3.UP * thickness])
	var patch := piece(parent, faceted_mesh(corners), at, Color("#6f8a4c", Surfaces.MOSS))
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return patch

static func beam(parent: Node3D, a: Vector3, b: Vector3, width: float, depth: float,
		tint: Color, solid := false) -> MeshInstance3D:
	var axis := (b - a).normalized()
	var reference := Vector3.BACK if absf(axis.dot(Vector3.BACK)) < 0.97 else Vector3.RIGHT
	var right := axis.cross(reference).normalized()
	var beam_mesh := block(parent, (a + b) * 0.5,
		Vector3(width, a.distance_to(b), depth), tint, minf(width, depth) * 0.14, solid)
	beam_mesh.basis = Basis(right, axis, right.cross(axis))
	return beam_mesh

static func vault_rail(parent: Node3D, center: Vector3, width: float, tint: Color) -> void:
	for side in [-1, 1]:
		block(parent, center + Vector3(side * width * 0.46, -0.27, 0), Vector3(0.14, 0.66, 0.29), Color("#6b5142", Surfaces.WOOD), 0.032, true)
	block(parent, center, Vector3(width, 0.29, 0.27), tint, 0.045, true)
	edge_mark(parent, center + Vector3.UP * 0.154, width * 0.79, Color("#ead4a6"))

static func edge_mark(parent: Node3D, at: Vector3, width: float, tint: Color) -> MeshInstance3D:
	var piece := block(parent, at, Vector3(width, 0.027, 0.118), tint, 0.012)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return piece

static func collider(parent: Node3D, shape: Shape3D, at := Vector3.ZERO, layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	body.position = at
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body

static func text_plate(parent: Node3D, value: String, at: Vector3, font_size: int,
		pixel_size: float, tone: Color) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.position = at
	label.font_size = font_size
	label.pixel_size = pixel_size
	label.outline_size = 0
	# The alpha of a palette color names a surface (see Surfaces).
	label.modulate = Color(tone, 1.0)
	label.no_depth_test = false
	parent.add_child(label)
	return label

## Batches scenery by tile. The physics shapes stay where they are.
static func bake_blocks(root: Node3D, finish: Material = null, size := 10.0) -> void:
	var tiles := {}
	var inverse := root.global_transform.affine_inverse()
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var source := candidate as MeshInstance3D
		if not source.has_meta(&"tint"):
			continue
		var at := inverse * source.global_position
		var tile := Vector3i(roundi(at.x / size), int(source.cast_shadow), roundi(at.z / size))
		if not tiles.has(tile):
			tiles[tile] = []
		tiles[tile].append(source)

	for tile: Vector3i in tiles:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var uvs := PackedVector2Array()
		var edges := PackedVector2Array()
		var indices := PackedInt32Array()
		var shadow := SurfaceTool.new()
		shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
		for source: MeshInstance3D in tiles[tile]:
			var shape := source.mesh.surface_get_arrays(0)
			var frame := inverse * source.global_transform
			footprints.push_back([source.global_transform.translated_local(source.mesh.get_aabb().get_center()), source.mesh.get_aabb().size])
			var corners: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
			var offset := vertices.size()
			# No two boards come from the same part of the tree.
			var mark := hash(frame.origin.snappedf(0.01))
			var shift := Vector2((mark & 1023) / 128.0, ((mark >> 10) & 1023) / 128.0)
			var tint: Color = source.get_meta(&"tint")
			var worn := Color(tint * (0.93 + ((mark >> 20) & 255) / 255.0 * 0.14), tint.a)
			var paint := PackedColorArray()
			paint.resize(corners.size())
			paint.fill(worn)
			vertices.append_array(frame * corners)
			normals.append_array(Transform3D(frame.basis.orthonormalized(), Vector3.ZERO) * (shape[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			colors.append_array(paint)
			uvs.append_array(Transform2D(0.0, shift) * (shape[Mesh.ARRAY_TEX_UV] as PackedVector2Array))
			edges.append_array(shape[Mesh.ARRAY_TEX_UV2])
			for i: int in shape[Mesh.ARRAY_INDEX]:
				indices.push_back(offset + i)
			if tile.y != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_shadow_box(shadow, source.mesh.get_aabb(), frame)
			source.mesh = null
			source.remove_meta(&"tint")
			if source.get_child_count() == 0:
				source.queue_free()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = edges
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, finish if finish != null else Surfaces.crafted())
		var batch := MeshInstance3D.new()
		batch.name = "Scenery_%d_%d_%d" % [tile.x, tile.y, tile.z]
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		batch.mesh = mesh
		root.add_child(batch)
		if tile.y != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			# The sun draws scenery once per shadow split. Plain boxes cast the
			# same shadow as the beveled blocks for a fraction of the triangles.
			var caster := MeshInstance3D.new()
			caster.name = "Shadow_%d_%d" % [tile.x, tile.z]
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			shadow.index()
			caster.mesh = shadow.commit()
			root.add_child(caster)
	_blocks.clear()

static func _shadow_box(surface: SurfaceTool, bounds: AABB, basis: Transform3D) -> void:
	# Slightly inset, so the box stays behind the rounded faces it stands in for.
	var half := bounds.size * 0.49
	var center := bounds.get_center()
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var tangent := Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP.cross(axis)
		var vertical := axis.cross(tangent)
		var corners := [axis - tangent - vertical, axis - tangent + vertical,
			axis + tangent - vertical, axis + tangent + vertical]
		for corner: int in [0, 1, 2, 2, 1, 3]:
			surface.add_vertex(basis * (center + (corners[corner] as Vector3) * half))

## A box with rounded edges. UV counts meters from the middle of each face, with
## V along the grain. UV2.x is 1 on the outer edge and 0 on the flat parts.
static func beveled_mesh(size: Vector3, bevel: float, upright := false) -> ArrayMesh:
	var key := [size, bevel, upright]
	if _blocks.has(key):
		return _blocks[key]
	var half := size * 0.5
	bevel = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.9)
	var inset := half - Vector3.ONE * bevel
	var grain := Vector3.UP if upright else Vector3.ZERO
	if not upright:
		grain[size.max_axis_index()] = 1.0
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var edges := PackedVector2Array()
	var indices := PackedInt32Array()
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var tangent := Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP.cross(axis)
		var vertical := axis.cross(tangent)
		var depth := axis.abs().dot(half)
		var h := tangent.abs().dot(half)
		var v := vertical.abs().dot(half)
		var turned := absf(tangent.dot(grain)) > 0.5
		var start := vertices.size()
		for row in 4:
			var y: float = [-v, -v + bevel, v - bevel, v][row]
			for column in 4:
				var x: float = [-h, -h + bevel, h - bevel, h][column]
				var bound := axis * depth + tangent * x + vertical * y
				var core := bound.clamp(-inset, inset)
				var normal := (bound - core).normalized()
				normals.push_back(normal)
				vertices.push_back(core + normal * bevel)
				uvs.push_back(Vector2(y, x) if turned else Vector2(x, y))
				edges.push_back(Vector2(1.0 if row % 3 == 0 or column % 3 == 0 else 0.0, 0.0))
		for row in 3:
			for column in 3:
				var a := start + row * 4 + column
				for corner: int in [a, a + 4, a + 1, a + 1, a + 4, a + 5]:
					indices.push_back(corner)
	_blocks[key] = _shape(vertices, normals, uvs, edges, indices)
	return _blocks[key]

## A tower or a cone. The texture goes around it a whole number of times.
static func round_mesh(bottom: float, top: float, height: float, sides := 24) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var edges := PackedVector2Array()
	var indices := PackedInt32Array()
	var around := roundf(TAU * maxf(bottom, top) * 0.84) / 0.84
	const ROWS := 4
	for row in ROWS + 1:
		var part := float(row) / ROWS
		for i in sides + 1:
			var out := Vector3(cos(i * TAU / sides), 0.0, sin(i * TAU / sides))
			vertices.push_back(out * lerpf(bottom, top, part) + Vector3.UP * (part - 0.5) * height)
			normals.push_back((out + Vector3.UP * (bottom - top) / height).normalized())
			uvs.push_back(Vector2(around * i / sides, -part * height))
			edges.push_back(Vector2(1.0 if row % ROWS == 0 else 0.0, 0.0))
	for row in ROWS:
		for i in sides:
			var a := row * (sides + 1) + i
			for corner: int in [a, a + 1, a + sides + 1, a + 1, a + sides + 2, a + sides + 1]:
				indices.push_back(corner)
	return _shape(vertices, normals, uvs, edges, indices)

## Loose triangles as a piece. Their UV lies flat on the side they face most.
static func faceted_mesh(corners: PackedVector3Array) -> ArrayMesh:
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var edges := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in corners.size() / 3:
		var normal := Plane(corners[i * 3], corners[i * 3 + 1], corners[i * 3 + 2]).normal
		var across := Vector3.UP.cross(normal).normalized() if absf(normal.y) < 0.95 else Vector3.RIGHT
		var down := across.cross(normal)
		for k in 3:
			var corner := corners[i * 3 + k]
			normals.push_back(normal)
			uvs.push_back(Vector2(corner.dot(across), corner.dot(down)))
			edges.push_back(Vector2.ZERO)
			indices.push_back(i * 3 + k)
	return _shape(corners, normals, uvs, edges, indices)

static func _shape(vertices: PackedVector3Array, normals: PackedVector3Array, uvs: PackedVector2Array,
		edges: PackedVector2Array, indices: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = edges
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
