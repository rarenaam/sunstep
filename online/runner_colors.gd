class_name RunnerColors
extends RefCounted
## Gives every player a hoodie of their own. The first one keeps the blue.

const SHADES := [Color("#0841cd"), Color("#051c6d"), Color("#2180ff")]
const HUES := [0.62, 0.055, 0.37, 0.79, 0.135, 0.93, 0.50, 0.0, 0.25, 0.70]
const LABELS := [Color("#8fc0ff"), Color("#ffb37a"), Color("#8ff0ab"), Color("#dba6ff"), Color("#ffe27d"),
	Color("#ff9fd0"), Color("#85f0ee"), Color("#ff9a90"), Color("#c9f07f"), Color("#b7aaff")]

static var _meshes := {}

static func label(slot: int) -> Color:
	return LABELS[posmod(slot, LABELS.size())]

static func dress(visual: RunnerAnimator, slot: int) -> void:
	slot = posmod(slot, HUES.size())
	if visual.model == null:
		return
	for node in visual.model.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if not part.has_meta(&"original"):
			part.set_meta(&"original", part.mesh)
		var original := part.get_meta(&"original") as ArrayMesh
		if slot == 0:
			part.mesh = original
			continue
		var key := [original, slot]
		if not _meshes.has(key):
			_meshes[key] = _dye(original, HUES[slot])
		part.mesh = _meshes[key]

static func _dye(original: ArrayMesh, hue: float) -> ArrayMesh:
	var dyed := ArrayMesh.new()
	for surface in original.get_surface_count():
		var arrays := original.surface_get_arrays(surface)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			for shade: Color in SHADES:
				if absf(colors[i].r - shade.r) + absf(colors[i].g - shade.g) + absf(colors[i].b - shade.b) < 0.03:
					colors[i] = Color.from_hsv(hue, shade.s * 0.92, shade.v)
					break
		arrays[Mesh.ARRAY_COLOR] = colors
		dyed.add_surface_from_arrays(original.surface_get_primitive_type(surface), arrays, [],
			OutfitFinish.lods(original, surface, colors.size()), OutfitFinish.FORMAT)
		dyed.surface_set_material(surface, original.surface_get_material(surface))
	return dyed
