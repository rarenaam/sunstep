extends SceneTree
## Grows the trunk of the trees: one skin over the stem, its branches and its
## roots, without seams. Run it again after a change to the shape:
## godot --headless --path . --script res://tools/bake_trees.gd
## It writes assets/trees/trunk.res and trunk_light.res, the version for shadows
## and for the distance. shaders/bark.gdshader explains what the corners carry.

const STEP := 0.045
## Cells in a block. Blocks far from the skin are skipped.
const BLOCK := 5
const FROM := Vector3(-1.62, -0.30, -1.62)
const CELLS := Vector3i(75, 105, 65)
## How softly one limb flows into the next, in meters.
const WEB := 0.17
const FULL := 3200
const LIGHT := 340
const OUT := "res://assets/trees/"

class Limb:
	var line := PackedVector3Array()
	var widths := PackedFloat32Array()
	var lengths := PackedFloat32Array()
	var sides := PackedVector3Array()
	var tiles := 1.0
	var start := 0.0
	var box := AABB()
	# What `seek` found last.
	var gap := 0.0
	var at := Vector2.ZERO

	func _init(path: Array, radii: Array, begin: float) -> void:
		start = begin
		const PARTS := 5
		for i in path.size() - 1:
			var before: Vector3 = path[maxi(i - 1, 0)]
			var after: Vector3 = path[mini(i + 2, path.size() - 1)]
			for part in PARTS + int(i == path.size() - 2):
				var t := float(part) / PARTS
				line.push_back((path[i] as Vector3).cubic_interpolate(path[i + 1], before, after, t))
				widths.push_back(lerpf(radii[i], radii[i + 1], t))
		var far := 0.0
		var side := Vector3.RIGHT
		for i in line.size():
			if i > 0:
				far += line[i].distance_to(line[i - 1])
			lengths.push_back(far)
			var ahead := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			side = (side - ahead * side.dot(ahead)).normalized()
			sides.push_back(side)
		tiles = maxf(1.0, roundf(TAU * radii[0] * 1.15))
		box = AABB(line[0], Vector3.ZERO)
		for point in line:
			box = box.expand(point)

	## How far a place is from this limb.
	func seek(place: Vector3, full := false) -> float:
		gap = INF
		var best := 0
		var share := 0.0
		for i in line.size() - 1:
			var way := line[i + 1] - line[i]
			var t := clampf((place - line[i]).dot(way) / way.length_squared(), 0.0, 1.0)
			var distance := place.distance_to(line[i] + way * t) - lerpf(widths[i], widths[i + 1], t)
			if distance < gap:
				gap = distance
				best = i
				share = t
		if full:
			var axis := (line[best + 1] - line[best]).normalized()
			var side := sides[best].lerp(sides[best + 1], share)
			side = (side - axis * side.dot(axis)).normalized()
			var out := place - line[best].lerp(line[best + 1], share)
			var girth := TAU * widths[0]
			at = Vector2(atan2(out.dot(axis.cross(side)), out.dot(side)) / TAU * tiles,
				start - lerpf(lengths[best], lengths[best + 1], share) * tiles / girth * 0.85)
		return gap

var _limbs: Array[Limb] = []
var _noise := FastNoiseLite.new()
var _known := {}

func _initialize() -> void:
	_noise.seed = 7
	_noise.frequency = 1.3
	_noise.fractal_octaves = 3
	_shape()
	var began := Time.get_ticks_msec()
	var skin := _skin()
	print("skin: %d triangles, %.1f s" % [skin[Mesh.ARRAY_INDEX].size() / 3, (Time.get_ticks_msec() - began) / 1000.0])
	_save(skin, FULL, "trunk")
	_save(skin, LIGHT, "trunk_light")
	quit()

func _shape() -> void:
	# The stem, and the branches that carry the crowns of PlantForge.
	_limb([Vector3(0.0, -0.45, 0.0), Vector3(0.0, 0.10, 0.0), Vector3(0.045, 0.62, 0.01), Vector3(-0.005, 1.18, 0.03), Vector3(0.05, 1.72, 0.0), Vector3(0.10, 2.12, -0.04)], [0.36, 0.31, 0.262, 0.236, 0.232, 0.205])
	_limb([Vector3(0.08, 1.95, -0.03), Vector3(0.03, 2.45, 0.05), Vector3(-0.10, 3.0, 0.07), Vector3(-0.04, 3.6, 0.0), Vector3(-0.17, 4.25, 0.03)], [0.175, 0.155, 0.125, 0.09, 0.045])
	_limb([Vector3(0.03, 1.50, 0.02), Vector3(-0.17, 1.95, 0.12), Vector3(-0.52, 2.42, 0.17), Vector3(-0.80, 2.98, 0.33), Vector3(-1.27, 3.56, 0.40)], [0.14, 0.135, 0.108, 0.08, 0.038])
	_limb([Vector3(0.07, 1.78, -0.02), Vector3(0.33, 2.25, -0.04), Vector3(0.74, 2.62, -0.13), Vector3(1.02, 3.16, -0.08), Vector3(1.45, 3.72, -0.15)], [0.14, 0.132, 0.10, 0.075, 0.036])
	_limb([Vector3(0.08, 1.88, -0.04), Vector3(0.16, 2.35, -0.32), Vector3(0.31, 2.76, -0.66), Vector3(0.27, 3.16, -1.0), Vector3(0.38, 3.52, -1.32)], [0.13, 0.12, 0.092, 0.068, 0.034])
	# Twigs up into the leaves.
	_limb([Vector3(-0.52, 2.42, 0.17), Vector3(-0.72, 2.66, 0.50), Vector3(-0.66, 3.10, 0.88)], [0.060, 0.050, 0.022])
	_limb([Vector3(-0.66, 2.70, 0.25), Vector3(-1.02, 2.90, 0.10), Vector3(-1.36, 3.22, -0.12)], [0.052, 0.040, 0.020])
	_limb([Vector3(0.70, 2.60, -0.13), Vector3(0.90, 2.80, 0.18), Vector3(1.05, 3.20, 0.55)], [0.058, 0.046, 0.022])
	_limb([Vector3(0.00, 2.72, 0.07), Vector3(0.12, 3.02, 0.36), Vector3(0.05, 3.46, 0.80)], [0.060, 0.048, 0.022])
	_limb([Vector3(0.28, 2.66, -0.58), Vector3(0.02, 2.90, -0.86), Vector3(-0.28, 3.25, -1.05)], [0.050, 0.040, 0.020])
	# Roots: none of them the same, and all of them end below the grass.
	for root: Array in [[0.15, 0.92, 0.155, 0.20], [1.30, 0.66, 0.125, -0.25], [2.35, 1.02, 0.160, 0.15], [3.55, 0.74, 0.135, 0.22], [4.45, 0.95, 0.150, -0.20], [5.55, 0.60, 0.120, -0.15]]:
		var out := Vector3(cos(root[0]), 0.0, sin(root[0]))
		var across: Vector3 = Vector3(-out.z, 0.0, out.x) * root[3]
		var far: float = root[1]
		var wide: float = root[2]
		_limb([out * 0.13 + Vector3.UP * 0.66, out * 0.25 + Vector3.UP * 0.30, out * lerpf(0.38, far, 0.25) + across * 0.25 + Vector3.UP * 0.075,
			out * lerpf(0.38, far, 0.65) + across * 0.8 - Vector3.UP * 0.02, out * far + across - Vector3.UP * 0.16], [wide * 0.55, wide * 0.85, wide * 0.78, wide * 0.55, wide * 0.25])

func _limb(path: Array, radii: Array) -> void:
	_limbs.push_back(Limb.new(path, radii, _limbs.size() * 0.37))

## How far a place is from the skin, below zero inside.
func _depth(place: Vector3) -> float:
	var whole := INF
	for limb in _limbs:
		if whole < INF and not limb.box.grow(0.36 + WEB + maxf(whole, 0.0)).has_point(place):
			continue
		var gap := limb.seek(place)
		var share := maxf(WEB - absf(whole - gap), 0.0) / WEB if whole < INF else 0.0
		whole = minf(whole, gap) - share * share * share * WEB / 6.0
	# An old tree is nowhere quite round.
	whole -= _noise.get_noise_3d(place.x * 2.4, place.y * 0.9, place.z * 2.4) * 0.045 * smoothstep(3.4, 1.6, place.y)
	# A scar where a branch once was.
	var scar := place.distance_to(Vector3(0.205, 1.20, 0.145))
	whole -= 0.040 * exp(-pow((scar - 0.085) / 0.040, 2.0))
	whole += 0.030 * exp(-pow(scar / 0.050, 2.0))
	return whole

func _normal(place: Vector3, reach := 0.012) -> Vector3:
	return Vector3(_depth(place + Vector3.RIGHT * reach) - _depth(place - Vector3.RIGHT * reach),
		_depth(place + Vector3.UP * reach) - _depth(place - Vector3.UP * reach),
		_depth(place + Vector3.BACK * reach) - _depth(place - Vector3.BACK * reach)).normalized()

func _corner(cell: Vector3i) -> float:
	if not _known.has(cell):
		_known[cell] = _depth(FROM + Vector3(cell) * STEP)
	return _known[cell]

## Surface nets: one point in every cell the skin runs through.
func _skin() -> Array:
	var seats := {}
	var points := PackedVector3Array()
	var cells: Array[Vector3i] = []
	for bx in CELLS.x / BLOCK:
		for by in CELLS.y / BLOCK:
			for bz in CELLS.z / BLOCK:
				var first := Vector3i(bx, by, bz) * BLOCK
				if absf(_depth(FROM + (Vector3(first) + Vector3.ONE * BLOCK * 0.5) * STEP)) > BLOCK * STEP * 0.95:
					continue
				for x in BLOCK:
					for y in BLOCK:
						for z in BLOCK:
							cells.push_back(first + Vector3i(x, y, z))
	for cell in cells:
		var middle := Vector3.ZERO
		var count := 0
		for axis in 3:
			for u in 2:
				for v in 2:
					var a := cell
					a[(axis + 1) % 3] += u
					a[(axis + 2) % 3] += v
					var b := a
					b[axis] += 1
					var da := _corner(a)
					var db := _corner(b)
					if (da < 0.0) != (db < 0.0):
						middle += Vector3(a).lerp(Vector3(b), da / (da - db))
						count += 1
		if count == 0:
			continue
		var place := FROM + middle / count * STEP
		for i in 2:
			place -= _normal(place) * clampf(_depth(place), -STEP * 0.5, STEP * 0.5)
		seats[cell] = points.size()
		points.push_back(place)
	var corners := PackedInt32Array()
	for cell: Vector3i in seats:
		for axis in 3:
			var next := cell
			next[axis] += 1
			var inside := _corner(cell) < 0.0
			if inside == (_corner(next) < 0.0):
				continue
			var side := Vector3i.ZERO
			side[(axis + 1) % 3] = 1
			var up := Vector3i.ZERO
			up[(axis + 2) % 3] = 1
			if not (seats.has(cell - side) and seats.has(cell - up) and seats.has(cell - side - up)):
				continue
			var ring: Array = [seats[cell], seats[cell - side], seats[cell - side - up], seats[cell - up]]
			if inside:
				ring.reverse()
			corners.append_array([ring[0], ring[1], ring[2], ring[0], ring[2], ring[3]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_INDEX] = corners
	return arrays

func _save(skin: Array, triangles: int, title: String) -> void:
	var points: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, skin)
	var tool := SurfaceTool.new()
	tool.create_from(raw, 0)
	var corners := tool.generate_lod(1.0, triangles * 3)
	var normals := {}
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, corners.size(), 3):
		# Every triangle belongs to the two limbs it is closest to.
		var middle := (points[corners[i]] + points[corners[i + 1]] + points[corners[i + 2]]) / 3.0
		var order := range(_limbs.size())
		for limb in _limbs:
			limb.seek(middle)
		order.sort_custom(func(a: int, b: int) -> bool: return _limbs[a].gap < _limbs[b].gap)
		var near := _limbs[order[0]]
		var other := _limbs[order[1]]
		var first_near := 0.0
		var first_other := 0.0
		for k in 3:
			var place := points[corners[i + k]]
			if not normals.has(corners[i + k]):
				normals[corners[i + k]] = _normal(place, 0.02)
			var normal: Vector3 = normals[corners[i + k]]
			near.seek(place, true)
			other.seek(place, true)
			if k == 0:
				first_near = near.at.x
				first_other = other.at.x
			near.at.x -= roundf((near.at.x - first_near) / near.tiles) * near.tiles
			other.at.x -= roundf((other.at.x - first_other) / other.tiles) * other.tiles
			var hidden := 0.0
			for reach: float in [0.06, 0.14, 0.30]:
				hidden += clampf((reach - _depth(place + normal * reach)) / reach, 0.0, 1.0) / 3.0
			# The share of the second limb, how open the place is, and its height.
			surface.set_color(Color(clampf(0.5 - (other.gap - near.gap) / 0.14, 0.0, 0.5), 1.0 - hidden, clampf(place.y / 4.0, 0.0, 1.0)))
			surface.set_normal(normal)
			surface.set_uv(near.at)
			surface.set_uv2(other.at)
			surface.add_vertex(place)
	surface.index()
	var mesh := surface.commit()
	print("%s: %d triangles, %d corners, saved %s" % [title, corners.size() / 3, (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
		error_string(ResourceSaver.save(mesh, OUT + title + ".res", ResourceSaver.FLAG_COMPRESS))])
