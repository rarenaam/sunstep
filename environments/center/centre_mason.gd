class_name CentreMason
extends RefCounted
## Builds what is not in the great arena itself: broken walls, columns, slabs
## in the air and frames for the rifts, from the same stone, brass and light.
## Everything becomes one mesh (see shaders/center/centre_stone.gdshader).

const STONE := 0
const BRASS := 1
const DARK := 4
const FAULT := 7
const SCRIPT := 8
const PALE := Color("#c4c3bd")
const GRAY := Color("#b0b4ba")
const NIGHT := Color("#76808c")
const GOLD := Color("#f2bc6e")
const GLOW := Color("#4fa6c4")

var _vertices := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uvs := PackedVector2Array()
var _extra := PackedVector2Array()
var _indices := PackedInt32Array()

## `low` and `high` say how much daylight reaches the foot and the top.
func add(mesh: Mesh, frame: Transform3D, tint: Color, kind: int, low := 0.55, high := 1.0) -> void:
	var shape := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = shape[Mesh.ARRAY_TEX_UV]
	var start := _vertices.size()
	var box := mesh.get_aabb()
	var upright := frame.basis.inverse().transposed()
	var shift := Vector2(start % 97, start % 61) * 0.037
	tint.a8 = kind
	for i in points.size():
		_vertices.push_back(frame * points[i])
		_normals.push_back((upright * normals[i]).normalized())
		_colors.push_back(tint)
		_uvs.push_back(uvs[i] * 0.30 + shift)
		_extra.push_back(Vector2(0.0, lerpf(low, high, clampf((points[i].y - box.position.y) / maxf(box.size.y, 0.01), 0.0, 1.0))))
	for index: int in shape[Mesh.ARRAY_INDEX]:
		_indices.push_back(start + index)

func block(frame: Transform3D, at: Vector3, size: Vector3, tint: Color, kind := STONE, bevel := 0.05, low := 0.8) -> void:
	add(WorldKit.beveled_mesh(size, minf(bevel, minf(size.x, minf(size.y, size.z)) * 0.4)), frame.translated_local(at), tint, kind, low)

## A piece of wall that came down flat, with a band of brass around it and a
## line of light that still works.
func wall(frame: Transform3D, size: Vector3) -> void:
	block(frame, Vector3(0.0, size.y * 0.5 - 0.2, 0.0), Vector3(size.x, size.y + 0.4, size.z), GRAY, STONE, 0.09, 0.45)
	block(frame, Vector3(0.0, 0.12, 0.0), Vector3(size.x + 0.24, 0.34, size.z + 0.24), NIGHT, STONE, 0.06, 0.5)
	block(frame, Vector3(0.0, size.y - 0.20, 0.0), Vector3(size.x + 0.07, 0.10, size.z + 0.07), GOLD, BRASS, 0.02)
	var long := size.x >= size.z
	for side: float in [-1.0, 1.0]:
		var out := (size.z if long else size.x) * 0.5 * side
		var strip := Vector3(size.x * 0.72, 0.045, 0.03) if long else Vector3(0.03, 0.045, size.z * 0.72)
		block(frame, Vector3(0.0, size.y * 0.52, out) if long else Vector3(out, size.y * 0.52, 0.0), strip, GLOW, SCRIPT, 0.01)

## A column that broke off.
func column(frame: Transform3D, size: Vector3, broken: Mesh) -> void:
	var wide := maxf(size.x, size.z)
	block(frame, Vector3(0.0, 0.25, 0.0), Vector3(wide * 1.30, 0.7, wide * 1.30), NIGHT, STONE, 0.10, 0.5)
	block(frame, Vector3(0.0, 0.72, 0.0), Vector3(wide * 1.12, 0.26, wide * 1.12), GOLD, BRASS, 0.05)
	block(frame, Vector3(0.0, size.y * 0.5, 0.0), Vector3(wide * 0.86, size.y, wide * 0.86), GRAY, STONE, 0.18, 0.6)
	for turn in 4:
		var rib := frame * Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3.ZERO)
		block(rib, Vector3(0.0, size.y * 0.5, wide * 0.44), Vector3(wide * 0.26, size.y - 0.5, 0.12), NIGHT, STONE, 0.03, 0.7)
		block(rib, Vector3(0.0, size.y * 0.52, wide * 0.505), Vector3(0.05, size.y * 0.55, 0.02), GLOW, SCRIPT, 0.008)
	block(frame, Vector3(0.0, size.y - 0.35, 0.0), Vector3(wide * 1.02, 0.18, wide * 1.02), GOLD, BRASS, 0.04)
	add(broken, frame.translated_local(Vector3(0.0, size.y + 0.05, 0.0)), GRAY, STONE)

## A slab in the air. The bright rim shows from below where there is a floor.
func ledge(frame: Transform3D, size: Vector3, rock: Mesh) -> void:
	block(frame, Vector3.ZERO, size, PALE, STONE, 0.08)
	block(frame, Vector3(0.0, 0.02, 0.0), Vector3(size.x + 0.10, 0.16, size.z + 0.10), GOLD, BRASS, 0.04)
	block(frame, Vector3(0.0, -0.11, 0.0), Vector3(size.x + 0.05, 0.05, size.z + 0.05), GLOW, SCRIPT, 0.01)
	block(frame, Vector3(0.0, size.y * 0.5 + 0.005, 0.0), Vector3(size.x * 0.62, 0.02, size.z * 0.62), NIGHT, STONE, 0.005)
	add(rock, frame.translated_local(Vector3(0.0, -size.y * 0.45, 0.0)), NIGHT, STONE, 0.75, 0.45)

func finish(material: Material) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _vertices
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_TEX_UV2] = _extra
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, material)
	var display := MeshInstance3D.new()
	display.mesh = mesh
	return display

## A splinter of the crystal: six uneven sides between two tips.
static func splinter(tall: float, wide: float, dice: RandomNumberGenerator) -> ArrayMesh:
	const SIDES := 6
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := Color("#1fb4df")
	tint.a8 = 1
	surface.set_color(tint)
	var rows := [PackedVector3Array(), PackedVector3Array()]
	for i in SIDES:
		var out := wide * dice.randf_range(0.82, 1.18)
		var turn := i * TAU / SIDES
		for row in 2:
			rows[row].push_back(Vector3(cos(turn) * out, tall * [-0.12, 0.16][row] + dice.randf_range(-0.05, 0.05) * tall, sin(turn) * out))
	for i in SIDES:
		var next := (i + 1) % SIDES
		for face: Array in [[Vector3.DOWN * tall * 0.5, rows[0][i], rows[0][next]], [rows[0][i], rows[1][i], rows[1][next]],
				[rows[0][i], rows[1][next], rows[0][next]], [rows[1][i], Vector3.UP * tall * 0.5, rows[1][next]]]:
			surface.set_normal(Plane(face[0], face[1], face[2]).normal)
			for corner: Vector3 in face:
				surface.add_vertex(corner)
	return surface.commit()
