class_name WorldKit
extends RefCounted

static var _materials: Dictionary = {}
static var _blocks: Dictionary = {}

static func material(tint: Color) -> StandardMaterial3D:
	if not _materials.has(tint):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = tint
		finish.roughness = 0.91
		_materials[tint] = finish
	return _materials[tint]

static func block(parent: Node3D, at: Vector3, size: Vector3, tint: Color,
		bevel := 0.06, solid := false) -> MeshInstance3D:
	var next := MeshInstance3D.new()
	next.mesh = beveled_mesh(size, bevel)
	next.material_override = material(tint)
	next.set_meta(&"trail_block", true)
	next.position = at
	parent.add_child(next)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		collider(next, shape)
	return next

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
		block(parent, center + Vector3(side * width * 0.46, -0.27, 0), Vector3(0.14, 0.66, 0.29), Color("#6b5142"), 0.032, true)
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
	label.modulate = tone
	label.no_depth_test = false
	parent.add_child(label)
	return label

static func bake_blocks(root: Node3D) -> void:
	# Batch opaque scenery by tile while retaining individual physics shapes.
	var tiles := {}
	var inverse := root.global_transform.affine_inverse()
	for candidate in root.find_children("*", "MeshInstance3D", true, false):
		var source := candidate as MeshInstance3D
		if not source.has_meta(&"trail_block"):
			continue
		var at := inverse * source.global_position
		var tile := Vector3i(floori(at.x / 10.0), int(source.cast_shadow), floori(at.z / 10.0))
		if not tiles.has(tile):
			tiles[tile] = []
		tiles[tile].append(source)

	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.91
	for tile: Vector3i in tiles:
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var indices := PackedInt32Array()
		var shadow := SurfaceTool.new()
		shadow.begin(Mesh.PRIMITIVE_TRIANGLES)
		for source: MeshInstance3D in tiles[tile]:
			var shape := source.mesh.surface_get_arrays(0)
			var basis := inverse * source.global_transform
			var local_vertices: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
			var local_normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
			var local_indices: PackedInt32Array = shape[Mesh.ARRAY_INDEX]
			var offset := vertices.size()
			var tint := (source.material_override as StandardMaterial3D).albedo_color
			for i in local_vertices.size():
				vertices.push_back(basis * local_vertices[i])
				normals.push_back((basis.basis * local_normals[i]).normalized())
				colors.push_back(tint)
			for i in local_indices:
				indices.push_back(offset + i)
			if tile.y != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				_shadow_box(shadow, source.mesh.get_aabb(), basis)
			source.mesh = null
			source.material_override = null
			if source.get_child_count() == 0:
				source.queue_free()
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, finish)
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
	_materials.clear()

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

static func beveled_mesh(size: Vector3, bevel: float) -> ArrayMesh:
	var key := Vector4(size.x, size.y, size.z, bevel)
	if _blocks.has(key):
		return _blocks[key]
	var half := size * 0.5
	bevel = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.9)
	var inset := half - Vector3.ONE * bevel
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var index_start := 0
	for axis: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
		var tangent := Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP.cross(axis)
		var vertical := axis.cross(tangent)
		var depth := axis.abs().dot(half)
		var h := tangent.abs().dot(half)
		var v := vertical.abs().dot(half)
		var columns := [-h, -h + bevel, h - bevel, h]
		var rows := [-v, -v + bevel, v - bevel, v]
		for row in rows:
			for column in columns:
				var bound := axis * depth + tangent * float(column) + vertical * float(row)
				var core := bound.clamp(-inset, inset)
				var normal := (bound - core).normalized()
				surface.set_normal(normal)
				surface.add_vertex(core + normal * bevel)
		for row in 3:
			for column in 3:
				var a := index_start + row * 4 + column
				for corner in [a, a + 4, a + 1, a + 1, a + 4, a + 5]:
					surface.add_index(corner)
		index_start += 16
	var mesh := surface.commit()
	_blocks[key] = mesh
	return mesh
