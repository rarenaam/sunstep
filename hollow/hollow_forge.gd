class_name HollowForge
extends RefCounted
## Builds the shapes of the Hollow: dark plates, curved blades and splinters.
## The alpha of a vertex color tells how much light of the Null shines through.

const FINISH := preload("res://shaders/hollow.gdshader")
const PLATE := Color("#1b1626")
const EDGE := Color("#3a2f55")
const LIT := Color("#b06bff")

static func finish(veins := 1.0, gloss := 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FINISH
	material.set_shader_parameter("veins", veins)
	material.set_shader_parameter("gloss", gloss)
	return material

## A blade along a path, with a diamond for a cross-section and a sharp tip.
static func blade(surface: SurfaceTool, path: Array, width: float, thickness: float, side: Vector3,
		tint := PLATE, light := 0.0) -> void:
	var rings := []
	for i in path.size():
		var along: Vector3 = (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
		var flat := side.slide(along).normalized()
		var edge := along.cross(flat).normalized()
		var part := float(i) / (path.size() - 1)
		# Widest a third of the way, then down to a point.
		var swell := smoothstep(-0.25, 0.34, part) * (1.0 - smoothstep(0.34, 1.0, part) * 0.985)
		rings.append([path[i] + edge * width * swell, path[i] + flat * thickness * swell,
			path[i] - edge * width * swell, path[i] - flat * thickness * swell])
	for i in path.size() - 1:
		for corner in 4:
			var next := (corner + 1) % 4
			_quad(surface, rings[i][corner], rings[i][next], rings[i + 1][next], rings[i + 1][corner], tint, light)
	_quad(surface, rings[0][3], rings[0][2], rings[0][1], rings[0][0], tint, light)

## A crystal with a long point above and a short one below.
static func splinter(surface: SurfaceTool, frame: Transform3D, size: Vector3, tint := PLATE, light := 0.0, sides := 5) -> void:
	var top := frame * Vector3(0, size.y * 0.70, 0)
	var bottom := frame * Vector3(0, -size.y * 0.30, 0)
	for i in sides:
		var a := frame * Vector3(cos(i * TAU / sides) * size.x, 0, sin(i * TAU / sides) * size.z)
		var b := frame * Vector3(cos((i + 1) * TAU / sides) * size.x, 0, sin((i + 1) * TAU / sides) * size.z)
		_face(surface, top, a, b, tint, light)
		_face(surface, bottom, b, a, tint, light)

## A smooth ball. With eye set, the shader draws a pupil on the side facing -Z.
static func ball(surface: SurfaceTool, center: Vector3, size: Vector3, tint := PLATE, eye := false,
		segments := 18, rows := 11, bumps := 0.0) -> void:
	var points := []
	for row in rows + 1:
		var tilt := PI * row / rows
		for column in segments + 1:
			var turn := TAU * column / segments
			var unit := Vector3(sin(tilt) * sin(turn), cos(tilt), -sin(tilt) * cos(turn))
			var bump := 1.0 + bumps * (sin(unit.x * 7.0 + unit.y * 4.0) * cos(unit.z * 6.0 - unit.y * 3.0))
			points.append([center + unit * size * bump, (unit / size).normalized(), unit])
	for row in rows:
		for column in segments:
			var a := row * (segments + 1) + column
			for corner: int in [a, a + segments + 1, a + 1, a + 1, a + segments + 1, a + segments + 2]:
				var point: Array = points[corner]
				surface.set_color(Color(tint, 0.0))
				surface.set_normal(point[1])
				# UV is the place on the eye, UV2 tells the shader to draw one.
				surface.set_uv(Vector2(point[2].x, point[2].y))
				surface.set_uv2(Vector2(1.0 if eye and point[2].z < 0.0 else 0.0, 0.0))
				surface.add_vertex(point[0])

static func arc(center: Vector3, reach: Vector2, from: float, to: float, steps := 8, lean := 0.0) -> Array:
	var path := []
	for i in steps + 1:
		var turn := lerpf(from, to, float(i) / steps)
		path.append(center + Vector3(lean * float(i) / steps, sin(turn) * reach.y, -cos(turn) * reach.x))
	return path

static func begin() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface

static func _quad(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color, light: float) -> void:
	_face(surface, a, b, c, tint, light)
	_face(surface, a, c, d, tint, light)

static func _face(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, tint: Color, light: float) -> void:
	var normal := (c - a).cross(b - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	for corner: Vector3 in [a, b, c]:
		surface.set_color(Color(tint, light))
		surface.set_normal(normal)
		surface.set_uv(Vector2.ZERO)
		surface.set_uv2(Vector2.ZERO)
		surface.add_vertex(corner)
