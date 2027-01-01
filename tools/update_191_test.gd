extends SceneTree
## 1.9.1: trees in one piece.

var _checks := 0
var _failures := 0

func _initialize() -> void:
	var full := _look(PlantForge.TRUNK, "the trunk")
	var light := _look(PlantForge.TRUNK_LIGHT, "the light trunk")
	_check(full.size <= 3600 and light.size <= 400, "both stay light enough (%d and %d triangles)" % [full.size, light.size])
	_check(full.box.position.distance_to(light.box.position) < 0.15 and full.box.end.distance_to(light.box.end) < 0.15, "and have the same outline")
	var forge := PlantForge.new(572401)
	var skin := forge.trunk().surface_get_material(0)
	_check(skin is ShaderMaterial and (skin as ShaderMaterial).shader == PlantForge.SKIN, "trunks wear bark")
	_check(forge.trunk(true).surface_get_material(0) == skin, "near and far the same bark")
	# The crowns of PlantForge hide the ends of the thick branches.
	for tip: Vector3 in [Vector3(-0.17, 4.25, 0.03), Vector3(-1.27, 3.56, 0.40), Vector3(1.45, 3.72, -0.15), Vector3(0.38, 3.52, -1.32)]:
		var gap := INF
		for point: Vector3 in full.points:
			gap = minf(gap, point.distance_to(tip))
		_check(gap < 0.25, "a branch reaches its crown at %s (%.2f m)" % [tip, gap])
	print("UPDATE 1.9.1 QA: %d passed, %d failed (%d checks)" % [_checks - _failures, _failures, _checks])
	quit(mini(_failures, 1))

func _look(mesh: ArrayMesh, title: String) -> Dictionary:
	var shape := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
	var corners: PackedInt32Array = shape[Mesh.ARRAY_INDEX]
	var names := {}
	var parent := PackedInt32Array()
	var seat := PackedInt32Array()
	for point in points:
		var key := point.snappedf(0.0005)
		if not names.has(key):
			names[key] = parent.size()
			parent.push_back(parent.size())
		seat.push_back(names[key])
	var root := func(i: int) -> int:
		while parent[i] != i:
			i = parent[i]
		return i
	var outward := 0
	for i in range(0, corners.size(), 3):
		var a := points[corners[i]]
		var face := (points[corners[i + 2]] - a).cross(points[corners[i + 1]] - a)
		outward += int(face.dot(normals[corners[i]] + normals[corners[i + 1]] + normals[corners[i + 2]]) > 0.0)
		for k in [1, 2]:
			parent[root.call(seat[corners[i + k]])] = root.call(seat[corners[i]])
	var pieces := {}
	for i in parent.size():
		pieces[root.call(i)] = true
	_check(pieces.size() == 1, "%s is one piece (%d)" % [title, pieces.size()])
	_check(outward > corners.size() / 3 * 0.95, "%s faces outward (%d of %d)" % [title, outward, corners.size() / 3])
	var box := mesh.get_aabb()
	_check(box.position.y < -0.05 and box.end.y > 4.0, "%s runs from below the grass into the leaves" % title)
	return {"size": corners.size() / 3, "box": box, "points": points}

func _check(passed: bool, title: String) -> void:
	_checks += 1
	if not passed:
		_failures += 1
	print("%s %s" % ["PASS" if passed else "FAIL", title])
