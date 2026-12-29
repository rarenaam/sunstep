class_name PlantForge
extends RefCounted
## Builds the shapes of everything that grows, and the boulders between them.
## Leaves come in two parts: round shapes that hold the form of a crown, and
## sprigs on top that are only drawn close by.

const LEAVES := preload("res://shaders/leaves.gdshader")
const CROWNS := {
	"oak": [Color("#48693c"), Color("#7c9545")],
	"willow": [Color("#416c54"), Color("#75985a")],
	"gold": [Color("#75673c"), Color("#b0994c")],
	"blossom": [Color("#8a7084"), Color("#cfb2bd")],
	"pine": [Color("#386355"), Color("#5f9058")]
}
const BROAD := 0
const NARROW := 1
const NEEDLES := 2
const BLOSSOM := 3
const BARK := Color("#5a4435", Surfaces.BARK)
const BOULDER := Color("#8d8b90", Surfaces.STONE)

## What trunks and boulders are made of.
var bark := BARK
var boulder := BOULDER
var _random := RandomNumberGenerator.new()
var _leaves := {}

func _init(seed_value: int) -> void:
	_random.seed = seed_value

## Leaves that sway with this strength.
func leaves(amplitude: float) -> ShaderMaterial:
	if not _leaves.has(amplitude):
		var finish := Surfaces.finish(LEAVES)
		finish.set_shader_parameter("amplitude", amplitude)
		_leaves[amplitude] = finish
	return _leaves[amplitude]

## A trunk with its branches, or with `caster` a light one like the crowns.
func trunk(caster := false) -> ArrayMesh:
	var surface := _surface(Surfaces.crafted())
	var fork := Vector3(0.12, 2.20, -0.08)
	if caster:
		_limb(surface, [Vector3(0.0, -0.12, 0.0), Vector3(0.03, 1.28, 0.0), fork, Vector3(-0.17, 4.25, 0.03)], [0.36, 0.235, 0.19, 0.07], 6, 1)
		for tip: Vector3 in [Vector3(-1.27, 3.56, 0.40), Vector3(1.45, 3.72, -0.15), Vector3(0.38, 3.52, -1.32)]:
			_limb(surface, [Vector3(0.08, 1.9, 0.0), tip], [0.16, 0.05], 4, 1)
		return surface.commit()
	_limb(surface, [Vector3(0.0, -0.12, 0.0), Vector3(0.02, 0.45, 0.0), Vector3(0.03, 1.28, 0.0), fork], [0.37, 0.29, 0.235, 0.19], 14)
	_limb(surface, [fork - Vector3.UP * 0.20, Vector3(0.0, 3.2, 0.0), Vector3(-0.17, 4.25, 0.03)], [0.19, 0.14, 0.07], 10)
	_limb(surface, [Vector3(0.08, 1.73, 0.03), Vector3(-0.52, 2.45, 0.18), Vector3(-1.27, 3.56, 0.40)], [0.16, 0.115, 0.055], 9)
	_limb(surface, [fork, Vector3(0.70, 2.85, -0.12), Vector3(1.45, 3.72, -0.15)], [0.158, 0.11, 0.05], 9)
	_limb(surface, [fork, Vector3(0.26, 2.82, -0.62), Vector3(0.38, 3.52, -1.32)], [0.145, 0.10, 0.045], 9)
	for i in 5:
		var out := Vector3.RIGHT.rotated(Vector3.UP, -i * TAU / 5.0)
		_limb(surface, [Vector3.UP * 0.52, out * 0.30 + Vector3.UP * 0.16, out * 0.86 - Vector3.UP * 0.10], [0.15, 0.135, 0.045], 8)
	return surface.commit()

## The crown of a tree, or with `caster` a light version of it for shadows and
## for the distance.
func crown(style: String, caster := false) -> ArrayMesh:
	var surface := _surface(leaves(0.31 if style == "willow" else 0.20))
	var tints: Array = CROWNS[style]
	var groups := [
		Vector4(0.0, 4.98, -0.18, 1.75), Vector4(-1.48, 3.96, 0.32, 1.48),
		Vector4(1.30, 4.03, 0.60, 1.51), Vector4(0.49, 3.99, -1.40, 1.45),
		Vector4(-0.43, 4.56, 1.27, 1.47), Vector4(-0.93, 5.49, -0.12, 1.11),
		Vector4(1.36, 4.88, -0.35, 1.046)
	]
	var middle := Vector3(0.0, 4.5, 0.0)
	var flat: float = {"oak": 0.78, "willow": 0.97}.get(style, 0.83)
	var picture := BLOSSOM if style == "blossom" else (NARROW if style == "willow" else BROAD)
	for i in groups.size():
		var group: Vector4 = groups[i]
		var center := Vector3(group.x, group.y, group.z)
		var size := Vector3(1.0, flat, 0.91) * group.w
		if caster:
			_lump(surface, center, size * 0.90, tints, 9, 6, 0.0)
		else:
			_lump(surface, center, size * 0.94, tints, 18, 11, 0.07)
			_sprigs(surface, center, size, middle, tints, picture, 44, 1.02)
		if style == "willow" and i < 5:
			var low := center + Vector3(group.x * 0.15, -0.84, 0.15)
			var hang := size * Vector3(0.56, 0.96, 0.62)
			if caster:
				_lump(surface, low, hang * 0.88, tints, 7, 5, 0.0)
			else:
				_lump(surface, low, hang * 0.92, tints, 13, 9, 0.07)
				_sprigs(surface, low, hang, middle, tints, picture, 20, 0.86)
	return surface.commit()

func pine(caster := false) -> ArrayMesh:
	var surface := _surface(leaves(0.13))
	for row in 5:
		var radius := 1.86 - row * 0.28
		var center := Vector3(0.08 * sin(row * 0.55), 2.78 + row * 0.68, 0.0)
		var size := Vector3(radius, 0.94, radius * 0.91)
		var tints := [(CROWNS.pine[0] as Color).lightened(row * 0.03), (CROWNS.pine[1] as Color).lightened(row * 0.03)]
		_lump(surface, center, size * (0.88 if caster else 0.95), tints, 10 if caster else 18, 6 if caster else 10, 0.0 if caster else 0.06)
		if not caster:
			_sprigs(surface, center - Vector3.UP * 0.1, size, center - Vector3.UP * 1.2, tints, NEEDLES, 46 - row * 6, 0.95)
	return surface.commit()

func bush() -> ArrayMesh:
	var surface := _surface(leaves(0.07))
	var tints := [Color("#41703f"), Color("#7d9f45")]
	var middle := Vector3(0.0, 0.3, 0.0)
	for i in 6:
		var turn := i * TAU / 5.0
		var center := Vector3(0.31 * cos(turn), 0.40 + (i % 3) * 0.058, 0.27 * sin(turn))
		var size := Vector3(0.43, 0.49, 0.37)
		if i == 5:
			center = Vector3(0.02, 0.66, -0.045)
			size = Vector3(0.42, 0.42, 0.35)
		_lump(surface, center, size * 0.94, tints, 11, 7, 0.07)
		_sprigs(surface, center, size, middle, tints, BROAD, 18, 0.42)
	return surface.commit()

func rock() -> ArrayMesh:
	var surface := _surface(Surfaces.crafted())
	_boulder(surface, Vector3(0.0, 0.26, 0.0), Vector3(0.72, 0.49, 0.50))
	_boulder(surface, Vector3(-0.47, 0.13, 0.26), Vector3(0.37, 0.29, 0.33))
	return surface.commit()

## Strands that hang over the edge. Local +Z points away from the island.
func ivy() -> ArrayMesh:
	var surface := _surface(leaves(0.09))
	var tints := [Color("#3c6a40"), Color("#749a45")]
	for i in 7:
		var x := (i - 3) * 0.27 + _random.randf_range(-0.08, 0.08)
		var length := _random.randf_range(0.8, 2.5)
		var parts := roundi(length * 4.0) + 2
		for part in parts:
			var t := (part + _random.randf() * 0.5) / parts
			var at := Vector3(x + sin(t * 4.0 + i) * 0.13, 0.10 - length * t, 0.22 + 0.10 * sin(t * PI))
			var tone: Color = (tints[1] as Color).lerp(tints[0], t * 0.9)
			_sprig(surface, at, Vector3(_random.randf_range(-0.4, 0.4), 0.35, 1.0).normalized(), Color(tone, t), BROAD, lerpf(0.60, 0.26, t))
	return surface.commit()

## Taller blades that stand out of the grass.
func tuft() -> ArrayMesh:
	var surface := _surface(leaves(0.10))
	for i in 15:
		var turn := i * 2.39996
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var across := Vector3(-out.z, 0.0, out.x) * 0.016
		var base := out * 0.13 * sqrt(i / 15.0)
		var tall := _random.randf_range(0.26, 0.56)
		var middle := base + out * tall * 0.13 + Vector3.UP * tall * 0.55
		var tip := base + out * tall * _random.randf_range(0.34, 0.62) + Vector3.UP * tall * 0.92
		var root := Color(Color("#2c4526"), 0.0)
		var half := Color(Color("#5d7a3a").lerp(Color("#6c8a3c"), _random.randf()), 0.45)
		var end := Color(Color("#93a352"), 1.0)
		var up := (Vector3.UP + out * 0.3).normalized()
		_face(surface, [base - across, middle - across * 0.8, base + across], [root, half, root], up)
		_face(surface, [base + across, middle - across * 0.8, middle + across * 0.8], [root, half, half], up)
		_face(surface, [middle - across * 0.8, tip, middle + across * 0.8], [half, end, half], up)
	return surface.commit()

func flowers() -> ArrayMesh:
	var surface := _surface(leaves(0.06))
	var shades := [Color("#f0ece2"), Color("#e9d9ae"), Color("#b7a5dc"), Color("#e2b25c"), Color("#f3f1f2")]
	for i in 5:
		var turn := i * TAU / 5.0
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var base := out * 0.13
		var peak := base + out * 0.09 + Vector3.UP * (0.19 + (i * 2 % 5) * 0.045)
		var across := Vector3(-out.z, 0.0, out.x) * 0.010
		var stem := Color("#47693b")
		_face(surface, [base - across, peak - across * 0.6, base + across], [Color(stem, 0.0), Color(stem, 0.8), Color(stem, 0.0)], out)
		_face(surface, [base + across, peak - across * 0.6, peak + across * 0.6], [Color(stem, 0.0), Color(stem, 0.8), Color(stem, 0.8)], out)
		var up := (Vector3.UP + out * 0.7).normalized()
		var right := up.cross(Vector3.UP).normalized()
		var ahead := right.cross(up)
		var tone: Color = shades[i]
		for petal in 6:
			var a := petal * TAU / 6.0
			var tip := peak + (right * cos(a) + ahead * sin(a)) * 0.055 + up * 0.012
			var left := peak + (right * cos(a - 0.42) + ahead * sin(a - 0.42)) * 0.034
			var side := peak + (right * cos(a + 0.42) + ahead * sin(a + 0.42)) * 0.034
			var dark := Color(tone.darkened(0.22), 0.8)
			_face(surface, [peak, left, tip], [dark, Color(tone, 0.8), Color(tone, 0.8)], up)
			_face(surface, [peak, tip, side], [dark, Color(tone, 0.8), Color(tone, 0.8)], up)
		for part in 3:
			var a := part * TAU / 3.0
			var gold := Color(Color("#d9a441"), 0.8)
			_face(surface, [peak + up * 0.022, peak + (right * cos(a) + ahead * sin(a)) * 0.017 + up * 0.010,
				peak + (right * cos(a + TAU / 3.0) + ahead * sin(a + TAU / 3.0)) * 0.017 + up * 0.010], [gold, gold, gold], up)
	return surface.commit()

func _surface(finish: Material) -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	return surface

## A round shape with leaves for a skin. The skin is laid on from six sides.
func _lump(surface: SurfaceTool, center: Vector3, size: Vector3, tints: Array, slices: int, stacks: int, uneven: float) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for row in stacks + 1:
		var polar := clampf(float(row) / stacks, 0.003, 0.997) * PI
		for i in slices:
			var turn := i * TAU / slices
			var out := Vector3(sin(polar) * cos(turn), cos(polar), sin(polar) * sin(turn))
			points.push_back(center + out * size * (1.0 + _random.randf_range(-uneven, uneven)))
			normals.push_back((out / size).normalized())
			var tint: Color = (tints[0] as Color).lerp(tints[1], smoothstep(-0.8, 1.0, out.y + _random.randf_range(-0.10, 0.10)))
			tint.a = lerpf(0.48, 1.0, (out.y + 1.0) * 0.5)
			colors.push_back(tint)
	for row in stacks:
		for i in slices:
			var a := row * slices + i
			var b := row * slices + (i + 1) % slices
			var side := (normals[a] + normals[b + slices]).abs()
			for corner: int in [a, a + slices, b, b, a + slices, b + slices]:
				var at := points[corner]
				var uv := Vector2(at.x, -at.y)
				if side.x >= side.y and side.x >= side.z:
					uv = Vector2(at.z, -at.y)
				elif side.y >= side.z:
					uv = Vector2(at.x, at.z)
				surface.set_color(colors[corner])
				surface.set_normal(normals[corner])
				surface.set_uv(uv)
				surface.set_uv2(Vector2.ZERO)
				surface.add_vertex(at)

## Sprigs spread evenly over a round shape.
func _sprigs(surface: SurfaceTool, center: Vector3, size: Vector3, middle: Vector3, tints: Array, picture: int, count: int, width: float) -> void:
	for i in count:
		var y := 1.0 - (i + 0.5) / count * 2.0
		var turn := i * 2.39996 + _random.randf_range(-0.3, 0.3)
		var out := Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
		var at := center + out * size * _random.randf_range(0.90, 1.04)
		# Shaded as part of the whole crown, so the lumps flow together.
		var normal := ((out / size).normalized() * 0.62 + (at - middle).normalized() * 0.38).normalized()
		var tint: Color = (tints[0] as Color).lerp(tints[1], clampf(smoothstep(-0.8, 1.0, y) + _random.randf_range(-0.16, 0.16), 0.0, 1.0))
		_sprig(surface, at, normal, Color(tint, lerpf(0.55, 1.0, (y + 1.0) * 0.5)), picture, width * _random.randf_range(0.78, 1.18))

## All corners of a sprig start in one point. The shader spreads them out.
func _sprig(surface: SurfaceTool, at: Vector3, normal: Vector3, tint: Color, picture: int, width: float) -> void:
	var sheet := Vector2(picture % 2, picture / 2) * 0.5
	for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		surface.set_color(tint)
		surface.set_normal(normal)
		surface.set_uv(sheet + corner * 0.4998)
		surface.set_uv2(Vector2(width, picture))
		surface.add_vertex(at)

## A trunk, a branch or a root through a row of points. The bark goes around a
## whole number of times.
func _limb(surface: SurfaceTool, path: Array, widths: Array, sides: int, steps := 3) -> void:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var tints := PackedColorArray()
	const TILES := 0.70
	var around := maxf(1.0, roundf(TAU * widths[0] * TILES)) / TILES
	var along := _random.randf() * 5.0
	var side := Vector3.RIGHT
	var rows := (path.size() - 1) * steps
	for row in rows + 1:
		var part := float(row) / steps
		var i := mini(int(part), path.size() - 2)
		var t := part - i
		var before: Vector3 = path[maxi(i - 1, 0)]
		var after: Vector3 = path[mini(i + 2, path.size() - 1)]
		var at := (path[i] as Vector3).cubic_interpolate(path[i + 1], before, after, t)
		var ahead := (path[i] as Vector3).cubic_interpolate(path[i + 1], before, after, minf(t + 0.05, 1.05)) - at
		var axis := ahead.normalized()
		side = (side - axis * side.dot(axis)).normalized()
		var up := axis.cross(side)
		var width := lerpf(widths[i], widths[i + 1], smoothstep(0.0, 1.0, t))
		if row > 0:
			along += at.distance_to(path[i].lerp(path[i + 1], maxf(0.0, t - 1.0 / steps)))
		for k in sides + 1:
			var turn := k * TAU / sides
			var out := side * cos(turn) + up * sin(turn)
			points.push_back(at + out * width * (1.0 + 0.05 * sin(turn * 3.0 + row)))
			normals.push_back(out)
			uvs.push_back(Vector2(around * k / sides, -along))
			tints.push_back(Color(bark.darkened(0.10 + 0.10 * sin(turn * 2.0 + row * 0.7)), bark.a))
	for row in rows:
		for k in sides:
			var a := row * (sides + 1) + k
			for corner: int in [a, a + 1, a + sides + 1, a + 1, a + sides + 2, a + sides + 1]:
				surface.set_color(tints[corner])
				surface.set_normal(normals[corner])
				surface.set_uv(uvs[corner])
				surface.set_uv2(Vector2.ZERO)
				surface.add_vertex(points[corner])

## A boulder with broad faces, the texture flat on each of them.
func _boulder(surface: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var corners := PackedVector3Array()
	const SLICES := 9
	const STACKS := 5
	var points := PackedVector3Array()
	for row in STACKS + 1:
		var polar := clampf(float(row) / STACKS, 0.003, 0.997) * PI
		for i in SLICES:
			var turn := (i + (row % 2) * 0.5) * TAU / SLICES
			var out := Vector3(sin(polar) * cos(turn), cos(polar), sin(polar) * sin(turn))
			points.push_back(center + out * size * _random.randf_range(0.84, 1.10))
	for row in STACKS:
		for i in SLICES:
			var a := row * SLICES + i
			var b := row * SLICES + (i + 1) % SLICES
			corners.append_array([points[a], points[a + SLICES], points[b], points[b], points[a + SLICES], points[b + SLICES]])
	var shape := WorldKit.faceted_mesh(corners).surface_get_arrays(0)
	var normals: PackedVector3Array = shape[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = shape[Mesh.ARRAY_TEX_UV]
	for i in corners.size():
		var out := ((corners[i] - center) / size).normalized()
		surface.set_color(Color(boulder.darkened(0.10 * (1.0 - out.y)), boulder.a))
		# Broad faces with worn, rounded corners.
		surface.set_normal((normals[i] * 0.72 + out * 0.45).normalized())
		surface.set_uv(uvs[i])
		surface.set_uv2(Vector2.ZERO)
		surface.add_vertex(corners[i])

func _face(surface: SurfaceTool, points: Array, tints: Array, normal: Vector3) -> void:
	for i in 3:
		surface.set_color(tints[i])
		surface.set_normal(normal)
		surface.set_uv(Vector2.ZERO)
		# A flat surface without a texture.
		surface.set_uv2(Vector2(-1.0, 0.0))
		surface.add_vertex(points[i])
