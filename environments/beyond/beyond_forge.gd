class_name BeyondForge
extends PlantForge
## Shapes that only The Beyond has: twisted trees, plants that shine, amethyst,
## stones that float, cut stones, lanterns, banners and chains.

const GLOW := preload("res://shaders/beyond/glow_plant.gdshader")
const AMETHYST := preload("res://shaders/beyond/amethyst.gdshader")
const BLACK_STONE := Color("#5d5570", Surfaces.STONE)
const PALE_STONE := Color("#786f8e", Surfaces.STONE)
const IRON := Color("#4b4558", Surfaces.METAL)
const GOLD := Color("#6f6146", Surfaces.METAL)
const FOLIAGE := {
	"plum": [Color("#5a2a74"), Color("#b763cf")],
	"rose": [Color("#6a2560"), Color("#c9629f")],
	"dusk": [Color("#38306f"), Color("#7f74c4")]
}
const THROUGH := Vector3(1.0, 0.72, 1.15)

var _glow := ShaderMaterial.new()
var _amethyst := ShaderMaterial.new()

func _init(seed_value: int) -> void:
	super(seed_value)
	_glow.shader = GLOW
	_amethyst.shader = AMETHYST
	bark = Color("#352c3c", Surfaces.BARK)
	boulder = BLACK_STONE

func amethyst() -> ShaderMaterial:
	return _amethyst

func leaves(amplitude: float) -> ShaderMaterial:
	var finish := super(amplitude)
	finish.set_shader_parameter("through", THROUGH)
	return finish

## A trunk that turned around itself for ages, and where its crowns sit.
func twisted_tree(lean: float, tall: float) -> Dictionary:
	var surface := _surface(Surfaces.crafted())
	var spine: Array[Vector3] = [Vector3(0.0, -0.3, 0.0)]
	var widths: Array[float] = [0.62]
	for i in range(1, 6):
		var part := i / 5.0
		var turn := part * 4.4 + lean * 2.0
		spine.push_back(Vector3(lean * 2.6 * part * part + 0.42 * sin(turn), tall * (part * 0.86 + 0.06), 0.40 * cos(turn) * part))
		widths.push_back(lerpf(0.46, 0.17, part))
	_limb(surface, spine, widths, 14, 5)
	# A second stem winds around the first.
	var winding: Array[Vector3] = []
	var thin: Array[float] = []
	for i in 6:
		var part := i / 5.0
		var turn := part * 6.6 + 1.0
		winding.push_back(spine[i] + Vector3(cos(turn), 0.0, sin(turn)) * lerpf(0.46, 0.14, part))
		thin.push_back(lerpf(0.23, 0.08, part))
	_limb(surface, winding, thin, 8, 5)
	for i in 7:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 7.0 + _random.randf_range(-0.25, 0.25))
		var far := _random.randf_range(1.2, 2.0)
		_limb(surface, [Vector3.UP * 0.62 + out * 0.12, out * 0.62 + Vector3.UP * 0.26, out * far * 0.8 + Vector3(out.z, 0.0, -out.x) * 0.3 + Vector3.UP * 0.08, out * far - Vector3.UP * 0.25], [0.26, 0.19, 0.12, 0.05], 8, 3)
	var tips := PackedVector3Array()
	for i in 6:
		var from := spine[3 + i % 3].lerp(spine[mini(4 + i % 3, 5)], 0.3)
		var turn := i * 2.399 + lean
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var far := _random.randf_range(1.5, 2.7) * tall / 5.0
		var elbow := from + out * far * 0.5 + Vector3.UP * _random.randf_range(0.0, 0.5)
		var tip := from + out * far + Vector3.UP * _random.randf_range(0.5, 1.3) + Vector3(-out.z, 0.0, out.x) * 0.5
		_limb(surface, [from, elbow, tip], [0.15, 0.10, 0.035], 7, 4)
		_limb(surface, [elbow, elbow + out * far * 0.3 - Vector3.UP * 0.15, elbow + out * far * 0.62 + Vector3(out.z, 0.25, -out.x) * 0.7], [0.07, 0.045, 0.015], 5, 3)
		tips.push_back(tip)
		tips.push_back(elbow + out * far * 0.62 + Vector3(out.z, 0.35, -out.x) * 0.7)
	tips.push_back(spine[5] + Vector3.UP * 0.3)
	return {"trunk": surface.commit(), "tips": tips}

## Flat clouds of leaves on the tips of the branches, with long strands below.
func twisted_crown(tips: PackedVector3Array, style: String, caster := false) -> ArrayMesh:
	var surface := _surface(leaves(0.24))
	var tints: Array = FOLIAGE[style]
	var middle := Vector3.ZERO
	for tip in tips:
		middle += tip / tips.size()
	middle.y -= 0.8
	for i in tips.size():
		var wide := _random.randf_range(0.85, 1.25) if i % 2 == 0 else _random.randf_range(0.55, 0.8)
		var size := Vector3(wide, wide * 0.44, wide * 0.9)
		var center := tips[i] + Vector3.UP * 0.12
		if caster:
			_lump(surface, center, size * 0.9, tints, 8, 5, 0.0)
			continue
		_lump(surface, center, size * 0.86, tints, 14, 8, 0.09)
		_sprigs(surface, center, size, middle, tints, BLOSSOM if i % 3 == 0 else BROAD, 30, 0.72)
	return surface.commit()

## Strands of small lights that hang from the branches. The root is at 0.
func strands() -> ArrayMesh:
	var surface := _surface(_glow)
	for i in 5:
		var root := Vector3(_random.randf_range(-0.5, 0.5), 0.0, _random.randf_range(-0.5, 0.5))
		var long := _random.randf_range(0.9, 2.1)
		for part in 9:
			var t := (part + 0.5) / 9.0
			var at := root + Vector3(sin(t * 5.0 + i) * 0.05, -t * long, cos(t * 4.0 + i) * 0.05)
			var size := lerpf(0.115, 0.045, t)
			var tint := Color("#8e4fc4").lerp(Color("#e08ae0"), t)
			tint.a = 0.25 + 0.55 * t
			for side in 2:
				_leaf(surface, at, Vector3(cos(part * 2.1 + side * PI), -0.55, sin(part * 2.1 + side * PI)).normalized() * size * 1.7, size, tint, t * 0.8, 1)
	return surface.commit()

## Long leaves in a crown, bright at the rim, that bow under their own weight.
func star_fern(tall: float, count: int, tint: Color, rim: Color) -> ArrayMesh:
	var surface := _surface(_glow)
	for i in count:
		var turn := i * 2.39996 + _random.randf_range(-0.2, 0.2)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var steep := _random.randf_range(0.7, 1.2)
		var long := tall * _random.randf_range(0.75, 1.15)
		var path := PackedVector3Array()
		var at := out * 0.05
		var way := (Vector3.UP * steep * 1.5 + out).normalized()
		const PARTS := 9
		for part in PARTS + 1:
			path.push_back(at)
			at += way * long / PARTS
			way = (way + Vector3.DOWN * 0.20 * (0.5 + part * 0.18) + out * 0.10).normalized()
		_blade(surface, path, long * 0.062, tint, rim)
	return surface.commit()

## A flower with a bell or a star on a bent stem, three together.
func moon_flowers(tint: Color, heart: Color) -> ArrayMesh:
	var surface := _surface(_glow)
	for i in 3:
		var turn := i * TAU / 3.0 + _random.randf_range(-0.4, 0.4)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var tall := _random.randf_range(0.32, 0.62)
		var stem := PackedVector3Array([out * 0.05, out * 0.08 + Vector3.UP * tall * 0.5, out * 0.16 + Vector3.UP * tall * 0.9, out * 0.24 + Vector3.UP * tall])
		_blade(surface, stem, 0.014, Color(0.10, 0.16, 0.16, 0.08), Color(0.12, 0.22, 0.22, 0.1))
		var top := stem[3]
		for petal in 6:
			var way := (Vector3.RIGHT.rotated(Vector3.UP, petal * TAU / 6.0 + i) + Vector3.UP * 0.55 + out * 0.3).normalized()
			_leaf(surface, top, way * 0.115, 0.045, Color(tint, 0.42), 1.0, 2)
		for petal in 3:
			var way := (Vector3.RIGHT.rotated(Vector3.UP, petal * TAU / 3.0) * 0.3 + Vector3.UP).normalized()
			_leaf(surface, top, way * 0.09, 0.022, Color(heart, 0.8), 1.0, 1)
		_leaf(surface, out * 0.04, (out + Vector3.UP * 0.7) * 0.24, 0.05, Color(0.13, 0.20, 0.20, 0.05), 0.5, 2)
	return surface.commit()

## Mushrooms with light below their caps.
func lamp_caps() -> ArrayMesh:
	var surface := _surface(_glow)
	for i in 5:
		var root := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (0.05 + i * 0.055)
		var tall := _random.randf_range(0.10, 0.30) * (1.0 if i > 0 else 1.4)
		var wide := tall * 0.52
		_ring(surface, root, root + Vector3.UP * tall, wide * 0.17, wide * 0.12, Color(0.45, 0.38, 0.62, 0.45), 0.2, 0.5, 6)
		_ring(surface, root + Vector3.UP * tall * 0.88, root + Vector3.UP * tall, wide, wide * 0.72, Color(0.42, 0.24, 0.74, 0.85), 0.9, 0.9, 10)
		_ring(surface, root + Vector3.UP * tall, root + Vector3.UP * tall * 1.18, wide * 0.72, 0.004, Color(0.34, 0.18, 0.62, 0.35), 0.9, 1.0, 10)
		_ring(surface, root + Vector3.UP * tall * 0.90, root + Vector3.UP * tall * 0.88, wide * 0.10, wide, Color(0.62, 0.52, 1.0, 1.0), 0.9, 1.0, 10)
	return surface.commit()

## A group of crystals. The middle one is `tall` meters high.
func crystals(tall: float, count: int) -> ArrayMesh:
	var surface := _surface(_amethyst)
	for i in count:
		var turn := i * 2.39996 + _random.randf_range(-0.3, 0.3)
		var part := float(i) / maxi(count, 1)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var way := (Vector3.UP + out * part * 1.15).normalized()
		var long := tall * lerpf(1.0, 0.34, part) * _random.randf_range(0.85, 1.1)
		_prism(surface, out * tall * 0.20 * part - way * 0.12, way, long, long * _random.randf_range(0.105, 0.145), 6)
	return surface.commit()

## One crystal with a point on both ends.
func shard(tall: float, wide: float) -> ArrayMesh:
	var surface := _surface(_amethyst)
	_prism(surface, Vector3.ZERO, Vector3.UP, tall * 0.62, wide, 6)
	_prism(surface, Vector3.ZERO, Vector3.DOWN, tall * 0.38, wide, 6, 0.10)
	return surface.commit()

## A rock that came loose: flat on top, a broken point below.
func loose_rock(size: Vector3) -> ArrayMesh:
	var corners := PackedVector3Array()
	const SLICES := 9
	var rings := []
	for ring: Vector2 in [Vector2(0.0, 0.10), Vector2(0.80, 0.08), Vector2(1.0, -0.06), Vector2(0.80, -0.36), Vector2(0.46, -0.70), Vector2(0.02, -1.0)]:
		var points := PackedVector3Array()
		for i in SLICES:
			var turn := i * TAU / SLICES
			points.push_back(Vector3(cos(turn) * ring.x, ring.y, sin(turn) * ring.x) * size * _random.randf_range(0.82, 1.14))
		rings.append(points)
	for ring in rings.size() - 1:
		for i in SLICES:
			var next := (i + 1) % SLICES
			corners.append_array([rings[ring][i], rings[ring][next], rings[ring + 1][i], rings[ring][next], rings[ring + 1][next], rings[ring + 1][i]])
	return WorldKit.faceted_mesh(corners)

## A stone that somebody put upright: it narrows, leans and has a broken top.
func standing_stone(tall: float, wide: float) -> ArrayMesh:
	var corners := PackedVector3Array()
	var rows := []
	const PARTS := 5
	for row in PARTS + 1:
		var part := float(row) / PARTS
		var half := wide * lerpf(0.56, 0.36, pow(part, 1.4))
		var points := PackedVector3Array()
		for corner: Vector2 in [Vector2(-1, -0.45), Vector2(-0.72, -0.72), Vector2(0.72, -0.72), Vector2(1, -0.45), Vector2(1, 0.45), Vector2(0.72, 0.72), Vector2(-0.72, 0.72), Vector2(-1, 0.45)]:
			var y := part * tall - 0.35
			if row == PARTS:
				y += corner.x * wide * 0.28 + _random.randf_range(-0.05, 0.05)
			# The front and the back stay flat for the signs.
			points.push_back(Vector3(corner.x * half + _random.randf_range(-0.03, 0.03), y, corner.y * half * 0.72))
		rows.append(points)
	for row in PARTS:
		for i in 8:
			var next := (i + 1) % 8
			corners.append_array([rows[row][i], rows[row][next], rows[row + 1][i], rows[row][next], rows[row + 1][next], rows[row + 1][i]])
	var top: PackedVector3Array = rows[PARTS]
	for i in range(1, 7):
		corners.append_array([top[0], top[i], top[i + 1]])
	return WorldKit.faceted_mesh(corners)

## A cut stone that is part of a ring, bent around Y. Local X runs along the
## ring, the middle of the stone lies in direction +Z.
static func ring_stone(inner: float, outer: float, angle: float, tall: float, bevel := 0.05) -> ArrayMesh:
	var middle := (inner + outer) * 0.5
	var source := WorldKit.beveled_mesh(Vector3(angle * middle, tall, outer - inner), bevel, true)
	var shape := source.surface_get_arrays(0)
	var points: PackedVector3Array = shape[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
	for i in points.size():
		var turn := points[i].x / middle
		var away := middle + points[i].z
		points[i] = Vector3(sin(turn) * away, points[i].y, cos(turn) * away)
		normals[i] = normals[i].rotated(Vector3.UP, turn)
	shape[Mesh.ARRAY_VERTEX] = points
	shape[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape)
	return mesh

## Signs along a part of a ring, flat in the plane of X and Y, or with `upright`
## as a hoop around Y. See shaders/beyond/sign.gdshader.
static func sign_ring(radius: float, wide: float, from: float, to: float, count: int, first: int, bright: float, ribbon: float, upright := false) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tone := Color(first / 255.0, bright, ribbon)
	const STEPS := 4
	var parts := count * STEPS
	for i in parts:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var part := (i + corner.x) / parts
			var turn := lerpf(from, to, part)
			var point: Vector3
			if upright:
				point = Vector3(cos(turn) * radius, (0.5 - corner.y) * wide, sin(turn) * radius)
			else:
				var away := radius + (0.5 - corner.y) * wide
				point = Vector3(cos(turn) * away, sin(turn) * away, 0.0)
			surface.set_color(tone)
			# The last corner of a sign stays inside its own cell.
			surface.set_uv(Vector2(float(i / STEPS) + (i % STEPS + corner.x) / STEPS * 0.9999, corner.y))
			surface.add_vertex(point)
	return surface.commit()

## Signs below each other on a flat stone, facing +Z.
static func sign_column(size: float, count: int, first: int, bright: float) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_color(Color(((first + i * 5) % 16) / 255.0, bright, 0.0))
			surface.set_uv(Vector2(corner.x * 0.9999, corner.y))
			surface.add_vertex(Vector3((corner.x - 0.5) * size, (count * 0.5 - i - corner.y) * size * 1.12, 0.0))
	return surface.commit()

## Cloth that hangs from a pole, a grid the shader can fold.
static func banner(wide: float, tall: float, sign: int, finish: Material) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	for row in 12:
		for column in 4:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var uv := Vector2((column + corner.x) / 4.0, (row + corner.y) / 12.0)
				surface.set_uv(uv)
				surface.set_uv2(Vector2(sign, 0.0))
				surface.set_normal(Vector3.BACK)
				surface.add_vertex(Vector3((uv.x - 0.5) * wide, -uv.y * tall, 0.0))
	surface.index()
	return surface.commit()

## A link of a chain that lies along Y.
static func link() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(Surfaces.crafted())
	const AROUND := 10
	const SIDES := 5
	var points := []
	for i in AROUND:
		var turn := i * TAU / AROUND
		var middle := Vector3(cos(turn) * 0.052, sin(turn) * 0.095, 0.0)
		var out := Vector3(cos(turn), sin(turn), 0.0)
		var ring := []
		for k in SIDES:
			var round := out * cos(k * TAU / SIDES) + Vector3.BACK * sin(k * TAU / SIDES)
			ring.append([middle + round * 0.019, round])
		points.append(ring)
	for i in AROUND:
		for k in SIDES:
			var a: Array = points[i][k]
			var b: Array = points[(i + 1) % AROUND][k]
			var c: Array = points[i][(k + 1) % SIDES]
			var d: Array = points[(i + 1) % AROUND][(k + 1) % SIDES]
			for corner: Array in [a, c, b, b, c, d]:
				surface.set_color(IRON)
				surface.set_normal(corner[1])
				surface.set_uv(Vector2(corner[0].x, corner[0].y) * 2.0)
				surface.set_uv2(Vector2(0.4, 0.0))
				surface.add_vertex(corner[0])
	surface.index()
	return surface.commit()

func _prism(surface: SurfaceTool, foot: Vector3, way: Vector3, long: float, wide: float, sides: int, dark := 0.0) -> void:
	var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := way.cross(side)
	var turned := _random.randf() * TAU
	var tip := foot + way * long + (side * _random.randf_range(-0.3, 0.3) + up * _random.randf_range(-0.3, 0.3)) * wide
	for i in sides:
		var a := side * cos(turned + i * TAU / sides) + up * sin(turned + i * TAU / sides)
		var b := side * cos(turned + (i + 1) * TAU / sides) + up * sin(turned + (i + 1) * TAU / sides)
		var low_a := foot + a * wide * 0.82
		var low_b := foot + b * wide * 0.82
		var high_a := foot + way * long * 0.74 + a * wide
		var high_b := foot + way * long * 0.74 + b * wide
		for face: Array in [[low_a, high_a, low_b], [low_b, high_a, high_b], [high_a, tip, high_b]]:
			var normal := Plane(face[0], face[1], face[2]).normal
			if normal.dot(a + b) < 0.0:
				normal = -normal
				face = [face[0], face[2], face[1]]
			for point: Vector3 in face:
				surface.set_normal(normal)
				surface.set_uv(Vector2(0.5, maxf(dark, clampf((point - foot).dot(way) / long, 0.0, 1.0))))
				surface.add_vertex(point)

func _leaf(surface: SurfaceTool, at: Vector3, way: Vector3, wide: float, tint: Color, sway: float, parts: int) -> void:
	var side := way.cross(Vector3.UP).normalized() * wide
	if side.length() < 0.001:
		side = Vector3.RIGHT * wide
	var normal := side.cross(way).normalized()
	var middle := at + way * 0.45 + normal * way.length() * 0.10 * parts
	for face: Array in [[at, middle - side, middle + side], [at + way, middle + side, middle - side]]:
		for k in 3:
			surface.set_color(tint)
			surface.set_normal(normal)
			surface.set_uv(Vector2(sway, 0.5 if k == 0 else (0.0 if k == 1 else 1.0)))
			surface.add_vertex(face[k])

func _blade(surface: SurfaceTool, path: PackedVector3Array, wide: float, tint: Color, rim: Color) -> void:
	var last := path.size() - 1
	var side := (path[last] - path[0]).cross(Vector3.UP).normalized()
	for part in last:
		var from := float(part) / last
		var to := float(part + 1) / last
		var broad := [wide * sin(PI * pow(from * 0.94 + 0.06, 0.7)), wide * sin(PI * pow(to * 0.94 + 0.06, 0.7))]
		var way := (path[part + 1] - path[part]).normalized()
		var normal := side.cross(way).normalized()
		for half in 2:
			var out := side if half == 0 else -side
			# The two halves fold along the middle.
			var edges := [path[part] + out * broad[0] + normal * broad[0] * 0.35, path[part + 1] + out * broad[1] + normal * broad[1] * 0.35]
			for corner: Array in [[path[part], from, 0.5], [edges[0], from, 0.0], [path[part + 1], to, 0.5], [path[part + 1], to, 0.5], [edges[0], from, 0.0], [edges[1], to, 0.0]]:
				surface.set_color(tint.lerp(rim, corner[1]))
				surface.set_normal((normal - out * 0.35).normalized())
				surface.set_uv(Vector2(corner[1], corner[2]))
				surface.add_vertex(corner[0])

func _ring(surface: SurfaceTool, a: Vector3, b: Vector3, wide_a: float, wide_b: float, tint: Color, from: float, to: float, sides: int) -> void:
	for i in sides:
		var one := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / sides)
		var two := Vector3.RIGHT.rotated(Vector3.UP, (i + 1) * TAU / sides)
		var slope := Vector3.UP * (wide_a - wide_b) / maxf(absf(b.y - a.y), 0.001)
		for corner: Array in [[a + one * wide_a, one, from], [b + one * wide_b, one, to], [a + two * wide_a, two, from], [a + two * wide_a, two, from], [b + one * wide_b, one, to], [b + two * wide_b, two, to]]:
			surface.set_color(tint)
			surface.set_normal((corner[1] + slope).normalized())
			surface.set_uv(Vector2(corner[2], 0.25))
			surface.add_vertex(corner[0])
