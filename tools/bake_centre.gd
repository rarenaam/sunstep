extends SceneTree
## Turns The_Centre.glb, the great arena from the Sunstep kit, into one light
## scene for the game: a handful of large meshes in place of more than six
## hundred small ones, with soft shade baked in. Run it once, when the arena
## itself changes:
##   godot --headless --path . --script res://tools/bake_centre.gd -- /path/to/The_Centre.glb

const OUT := "res://assets/centre/centre.scn"
const TAKE := "Centre_Loop"
## What every material becomes: which shader draws it and which number it has
## there (see shaders/center/centre_stone.gdshader and centre_heart.gdshader).
const KINDS := {
	"Ashlar • Basalt": ["stone", 0], "Ashlar • Pumice": ["stone", 0], "Ashlar • Shale": ["stone", 0], "Ashlar • Alabaster": ["stone", 0],
	"Stone • Breccia": ["stone", 0], "Stone • Chasm": ["stone", 4],
	"Alloy • Sun brass": ["stone", 1], "Alloy • Electrum": ["stone", 2], "Alloy • Verdigris": ["stone", 2],
	"Relic • Autumn": ["stone", 3], "Relic • Saffron": ["stone", 3], "Relic • Cedar": ["stone", 4],
	"Relic • Petrol silk": ["stone", 5], "Relic • Gold thread": ["stone", 6],
	"Flux • Fault": ["stone", 7], "Flux • Script": ["stone", 8], "Relic • Lantern": ["stone", 9], "Vault • Sparks": ["stone", 10],
	"Distance • Dusk Breccia": ["stone", 11], "Distance • Dusk Pumice": ["stone", 11], "Distance • Ash Breccia": ["stone", 11], "Distance • Ash Pumice": ["stone", 11],
	"Relic • Lichen": ["stone", 12],
	"Heart • Lazuli": ["heart", 0], "Heart • Iolite": ["heart", 0], "Heart • Abyss": ["heart", 0], "Heart • Lagoon": ["heart", 1],
	"Heart • Ice": ["heart", 1], "Heart • Caustic": ["heart", 1],
	"Heart • Lode": ["heart", 2], "Heart • Corona": ["heart", 3], "Heart • Nucleus": ["heart", 4],
	"Vault • Afterlight": ["vault", 0], "Vault • Broken globe": ["globe", 0], "Vault • Ionosphere": ["globe", 1], "Vault • Umbra": ["globe", 2]
}
const FLOOR := ["Course", "Foundation", "Ephemeris", "Lunar", "Solstice", "Stress", "Processional"]
const UNDER := ["Escarpment", "Root"]
## What nobody can walk through, apart from leaves, cloth and light.
const WALLS := ["Votive", "Processional", "Outcrop", "Amber", "Transit"]
const SOFT := ["Relic • Autumn", "Relic • Saffron", "Flux • Fault", "Flux • Script", "Relic • Lantern", "Relic • Lichen", "Alloy • Electrum"]
const RAYS := 20

class Heap:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	## How far wind moves it, and how much daylight reaches it.
	var extra := PackedVector2Array()
	## Around which point a loose splinter turns, and when.
	var pivots := PackedFloat32Array()
	var indices := PackedInt32Array()

var _walls := PackedVector3Array()
var _rays := PackedVector3Array()

func _initialize() -> void:
	_bake.call_deferred(OS.get_cmdline_user_args()[0])

func _bake(path: String) -> void:
	for i in RAYS:
		var up := 1.0 - (i + 0.5) / RAYS
		_rays.push_back(Vector3(cos(i * 2.39996) * sqrt(1.0 - up * up), up, sin(i * 2.39996) * sqrt(1.0 - up * up)))
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	document.append_from_file(path, state)
	var source := document.generate_scene(state)
	root.add_child(source)
	var player: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
	var take: Animation = player.get_animation(TAKE if player.has_animation(TAKE) else "Centre")
	var moving := {}
	for i in take.get_track_count():
		moving[str(take.track_get_path(i)).get_slice(":", 0)] = true
	var scene := Node3D.new()
	scene.name = "Centre"
	root.add_child(scene)
	var still := {}
	var splinters := {}
	var heart: Node3D
	_walk(source, source, scene, scene, moving, still, splinters)
	heart = scene.find_child("Heart_of_the_Universe", true, false)
	for name: String in still:
		_commit(scene, scene, name, still[name], false, name.begins_with("Rim") or name == "Under")
		if name.begins_with("Rim"):
			_cast(scene, name.replace("Rim", "Shadow"), still[name].stone)
	_commit(heart, scene, "Splinters", splinters, false, false)
	var wall := StaticBody3D.new()
	wall.name = "Walls"
	wall.collision_mask = 0
	scene.add_child(wall)
	wall.owner = scene
	var barrier := ConcavePolygonShape3D.new()
	barrier.set_faces(_walls)
	var holder := CollisionShape3D.new()
	holder.shape = barrier
	wall.add_child(holder)
	holder.owner = scene
	print("wall triangles ", _walls.size() / 3)
	# The movements of what still moves by itself.
	var kept := take.duplicate(true) as Animation
	for i in range(kept.get_track_count() - 1, -1, -1):
		if scene.get_node_or_null(NodePath(str(kept.track_get_path(i)).get_slice(":", 0))) == null:
			kept.remove_track(i)
	kept.loop_mode = Animation.LOOP_LINEAR
	kept.optimize(0.004, 0.004, 3)
	var library := AnimationLibrary.new()
	library.add_animation(&"drift", kept)
	var mover := AnimationPlayer.new()
	mover.name = "Mover"
	mover.add_animation_library(&"", library)
	mover.autoplay = "drift"
	scene.add_child(mover)
	mover.owner = scene
	var packed := PackedScene.new()
	packed.pack(scene)
	print("saved: ", ResourceSaver.save(packed, OUT, ResourceSaver.FLAG_COMPRESS))
	var draws := 0
	var corners := 0
	for shape: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		draws += shape.mesh.get_surface_count()
		for i in shape.mesh.get_surface_count():
			corners += shape.mesh.surface_get_array_index_len(i) / 3
	print("surfaces ", draws, " triangles ", corners, " tracks ", kept.get_track_count())
	quit()

func _begins(name: String, list: Array) -> bool:
	return list.any(func(start: String) -> bool: return name.begins_with(start))

func _walk(node: Node, source: Node3D, parent: Node3D, scene: Node3D, moving: Dictionary, still: Dictionary, splinters: Dictionary) -> void:
	for child: Node in node.get_children():
		if not child is Node3D:
			continue
		var name := str(child.name)
		if name.begins_with("Splinter"):
			_gather(splinters, child, (child as Node3D).transform, true)
			continue
		if not moving.has(str(source.get_path_to(child))) and child is MeshInstance3D:
			var place: Transform3D = source.global_transform.affine_inverse() * (child as Node3D).global_transform
			var group := "Floor" if _begins(name, FLOOR) else ("Under" if _begins(name, UNDER) else "")
			if name.begins_with("Afterlight"):
				group = "Vault"
			if group.is_empty():
				var at: Vector3 = place * (child as MeshInstance3D).get_aabb().get_center()
				group = "Rim_%d" % (int(at.x > 0.0) + 2 * int(at.z > 0.0))
			if not still.has(group):
				still[group] = {}
			_gather(still[group], child, place)
			if _begins(name, WALLS):
				_wall_off(child, place)
			_walk(child, source, parent, scene, moving, still, splinters)
			continue
		var next := Node3D.new() if not child is MeshInstance3D else MeshInstance3D.new()
		next.name = name
		next.transform = (child as Node3D).transform
		parent.add_child(next)
		next.owner = scene
		if child is MeshInstance3D:
			var heaps := {}
			_gather(heaps, child, Transform3D.IDENTITY)
			for part: Node in child.get_children():
				if part is MeshInstance3D and not moving.has(str(source.get_path_to(part))):
					_gather(heaps, part, (part as Node3D).transform)
			(next as MeshInstance3D).mesh = _mesh(heaps, name.begins_with("Exile"), name.begins_with("Exile") or name.begins_with("Transit") or name.begins_with("Lost"))
			next.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if name.begins_with("Transit") else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			for part: Node in child.get_children():
				if moving.has(str(source.get_path_to(part))):
					push_error("Something moves on top of something that moves: %s" % part.name)
		if child is MeshInstance3D:
			continue
		_walk(child, source, next, scene, moving, still, splinters)

func _wall_off(shape: MeshInstance3D, place: Transform3D) -> void:
	for surface in shape.mesh.get_surface_count():
		if (shape.mesh.surface_get_material(surface) as BaseMaterial3D).resource_name in SOFT:
			continue
		var arrays := shape.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var face := [place * points[indices[i]], place * points[indices[i + 1]], place * points[indices[i + 2]]]
			# Nobody gets higher than this, and nobody notices a pebble.
			if minf(face[0].y, minf(face[1].y, face[2].y)) < 14.0 and (face[1] - face[0]).cross(face[2] - face[0]).length() > 0.01:
				_walls.append_array(face)

func _gather(heaps: Dictionary, shape: MeshInstance3D, place: Transform3D, turning := false) -> void:
	var cloth: Array[AABB] = _banners(shape) if str(shape.name).begins_with("Pennon") else ([] as Array[AABB])
	var upright := place.basis.inverse().transposed()
	for surface in shape.mesh.get_surface_count():
		var paint := shape.mesh.surface_get_material(surface) as BaseMaterial3D
		var kind: Array = KINDS[paint.resource_name]
		if not heaps.has(kind[0]):
			heaps[kind[0]] = Heap.new()
		var heap: Heap = heaps[kind[0]]
		var arrays := shape.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ways: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
		var start := heap.vertices.size()
		var tint := Color(paint.albedo_color, 1.0)
		tint.a8 = kind[1]
		for i in points.size():
			heap.vertices.push_back(place * points[i])
			heap.normals.push_back((upright * ways[i]).normalized())
			heap.colors.push_back(tint)
			heap.uvs.push_back(uvs[i] if i < uvs.size() else Vector2.ZERO)
			var sway := 1.0 if kind[0] == "stone" and kind[1] == 3 else 0.0
			for banner in cloth:
				if banner.has_point(points[i]):
					sway = clampf((banner.end.y - points[i].y) / banner.size.y, 0.0, 1.0)
					break
			heap.extra.push_back(Vector2(sway, 1.0))
			if turning:
				heap.pivots.append_array([place.origin.x, place.origin.y, place.origin.z, float(shape.get_index())])
		for index: int in arrays[Mesh.ARRAY_INDEX]:
			heap.indices.push_back(start + index)

## Where the banners of a group hang, so that each one moves as a whole.
func _banners(shape: MeshInstance3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for surface in shape.mesh.get_surface_count():
		var arrays := shape.mesh.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, indices.size(), 3):
			var box := AABB(points[indices[i]], Vector3.ZERO).expand(points[indices[i + 1]]).expand(points[indices[i + 2]]).grow(0.12)
			var joined := true
			while joined:
				joined = false
				for k in boxes.size():
					if boxes[k].intersects(box):
						box = box.merge(boxes[k])
						boxes.remove_at(k)
						joined = true
						break
			boxes.append(box)
	return boxes

func _commit(parent: Node3D, scene: Node3D, name: String, heaps: Dictionary, shadow: bool, shade: bool) -> void:
	var next := MeshInstance3D.new()
	next.name = name
	next.mesh = _mesh(heaps, false, shade)
	next.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(next)
	next.owner = scene

## The sun draws a scene once per shadow split, so shadows come from a much
## simpler copy that nobody sees.
func _cast(scene: Node3D, name: String, heap: Heap) -> void:
	var solid := PackedInt32Array()
	for i in range(0, heap.indices.size(), 3):
		if heap.colors[heap.indices[i]].a8 in [0, 1, 3, 4, 5]:
			solid.append_array([heap.indices[i], heap.indices[i + 1], heap.indices[i + 2]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = heap.vertices
	arrays[Mesh.ARRAY_NORMAL] = heap.normals
	arrays[Mesh.ARRAY_INDEX] = solid
	var maker := ImporterMesh.new()
	maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	maker.generate_lods(60.0, 60.0, [])
	var fewer := solid
	for i in maker.get_surface_lod_count(0):
		fewer = maker.get_surface_lod_indices(0, i)
		if fewer.size() < solid.size() * 0.34:
			break
	var plain := SurfaceTool.new()
	plain.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in fewer:
		plain.add_vertex(heap.vertices[index])
	plain.index()
	var caster := MeshInstance3D.new()
	caster.name = name
	caster.mesh = plain.commit(null, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	(caster.mesh as ArrayMesh).surface_set_name(0, "stone")
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	scene.add_child(caster)
	caster.owner = scene
	print(name, " ", solid.size() / 3, " to ", fewer.size() / 3)

func _mesh(heaps: Dictionary, simpler: bool, shade: bool) -> ArrayMesh:
	if shade:
		_shade(heaps)
	var maker := ImporterMesh.new()
	for finish: String in heaps:
		var heap: Heap = heaps[finish]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = heap.vertices
		arrays[Mesh.ARRAY_NORMAL] = heap.normals
		arrays[Mesh.ARRAY_COLOR] = heap.colors
		arrays[Mesh.ARRAY_TEX_UV] = heap.uvs
		if finish in ["stone"]:
			arrays[Mesh.ARRAY_TEX_UV2] = heap.extra
		arrays[Mesh.ARRAY_INDEX] = heap.indices
		var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if finish != "vault" else 0
		if not heap.pivots.is_empty():
			arrays[Mesh.ARRAY_CUSTOM0] = heap.pivots
			flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, finish, flags)
	if simpler:
		maker.generate_lods(25.0, 60.0, [])
	return maker.get_mesh()

## How much of the sky every corner sees past the rest of its own mesh.
func _shade(heaps: Dictionary) -> void:
	const FAR := 7.0
	var corners := PackedVector3Array()
	for finish: String in heaps:
		for index: int in heaps[finish].indices:
			corners.push_back(heaps[finish].vertices[index])
	var wall := TriangleMesh.new()
	wall.create_from_faces(corners)
	if not heaps.has("stone"):
		return
	var heap: Heap = heaps.stone
	var known := {}
	for i in heap.vertices.size():
		var normal := heap.normals[i]
		var key := [heap.vertices[i].snappedf(0.01), normal.snappedf(0.1)]
		if not known.has(key):
			var side := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
			var frame := Basis(side, normal, side.cross(normal))
			var from := heap.vertices[i] + normal * 0.06
			var open := 0.0
			for ray in _rays:
				var hit := wall.intersect_ray(from, frame * ray)
				open += 1.0 if hit.is_empty() else clampf(from.distance_to(hit.position) / FAR, 0.0, 1.0)
			known[key] = open / RAYS
		heap.extra[i].y = known[key]
