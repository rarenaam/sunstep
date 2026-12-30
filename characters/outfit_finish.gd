class_name OutfitFinish
extends RefCounted
## Gives a character skin, hair and cloth instead of one flat material. The
## models have colors per vertex and no texture coordinates, so this keeps the
## place of every vertex at rest. Weave and strands stick to that place and do
## not slide when the character moves.

const SHADER := preload("res://shaders/outfit.gdshader")
## The runner has textures. Their models are told apart by their UVs.
const RUNNER_SHADER := preload("res://shaders/runner.gdshader")
const RUNNER_TEXTURES := {
	"outfit_color": preload("res://assets/characters/runner_color.png"),
	"outfit_normal": preload("res://assets/characters/runner_normal.png"),
	"outfit_traits": preload("res://assets/characters/runner_traits.png")
}
const SKIN := 0.0
const HAIR := 1.0
const KNIT := 2.0
const DENIM := 3.0
const HARD := 4.0
## How the two extra values per vertex are stored.
const FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT

static var _dressed := {}
static var _finish: ShaderMaterial
static var _runner_finish: ShaderMaterial

static func dress(body: MeshInstance3D) -> void:
	if body.mesh == null or body.skin == null:
		return
	if not _dressed.has(body.mesh):
		# The villagers from tools/make_folk.gd have been through this already.
		var ready := (body.mesh as ArrayMesh) != null and (body.mesh as ArrayMesh).surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0 != 0
		_dressed[body.mesh] = body.mesh if ready else _with_rest(body.mesh)
	body.mesh = _dressed[body.mesh]
	if _finish == null:
		_finish = Surfaces.finish(SHADER)
		_runner_finish = Surfaces.finish(RUNNER_SHADER)
		for part: String in RUNNER_TEXTURES:
			_runner_finish.set_shader_parameter(part, RUNNER_TEXTURES[part])
	for surface in body.mesh.get_surface_count():
		var own := body.mesh.surface_get_material(surface)
		if own == null or not own.resource_name.begins_with("Mark"):
			var textured := (body.mesh as ArrayMesh).surface_get_format(surface) & Mesh.ARRAY_FORMAT_TEX_UV != 0
			body.set_surface_override_material(surface, _runner_finish if textured else _finish)

static func _with_rest(source: Mesh) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for surface in source.get_surface_count():
		var arrays := source.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var tints: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var textured: bool = arrays[Mesh.ARRAY_TEX_UV] != null
		var rest := PackedFloat32Array()
		var facing := PackedFloat32Array()
		rest.resize(vertices.size() * 4)
		facing.resize(vertices.size() * 3)
		var known := {}
		for i in vertices.size():
			var at := vertices[i]
			var tint := tints[i]
			var stuff: float
			if textured:
				# The model says it itself, in the alpha of its colors.
				stuff = roundf((1.0 - tint.a) * 8.0)
			else:
				var key := Vector4(tint.r, tint.g, tint.b, 1.0 if at.y > 1.38 else (-1.0 if at.y < 0.155 else 0.0))
				if not known.has(key):
					known[key] = _stuff(tint.linear_to_srgb(), at.y)
				stuff = known[key]
			rest[i * 4] = at.x
			rest[i * 4 + 1] = at.y
			rest[i * 4 + 2] = at.z
			rest[i * 4 + 3] = stuff
			facing[i * 3] = normals[i].x
			facing[i * 3 + 1] = normals[i].y
			facing[i * 3 + 2] = normals[i].z
		arrays[Mesh.ARRAY_CUSTOM0] = rest
		arrays[Mesh.ARRAY_CUSTOM1] = facing
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods(source, surface, vertices.size()), FORMAT)
		mesh.surface_set_material(surface, source.surface_get_material(surface))
	return mesh

## The lighter versions for a distance, which the importer made.
static func lods(source: Mesh, surface: int, count: int) -> Dictionary:
	var found := {}
	for lod: Dictionary in RenderingServer.mesh_get_surface(source.get_rid(), surface).get("lods", []):
		var data: PackedByteArray = lod.index_data
		var indices := PackedInt32Array()
		if count > 65535:
			indices = data.to_int32_array()
		else:
			for i in data.size() / 2:
				indices.push_back(data.decode_u16(i * 2))
		found[lod.edge_length] = indices
	return found

## What a part is made of, told from its color and its height on the body.
static func _stuff(tint: Color, height: float) -> float:
	var warm := tint.h < 0.11 or tint.h > 0.97
	if warm and tint.v > 0.88 and tint.s > 0.2 and tint.s < 0.45:
		return SKIN
	if tint.h > 0.98 or tint.h < 0.02:
		return SKIN if tint.s > 0.62 else HARD
	if height > 1.38:
		return HAIR if warm and tint.v < 0.72 and tint.s > 0.4 else HARD
	if height < 0.155:
		return HARD
	return DENIM if height < 0.93 else KNIT
