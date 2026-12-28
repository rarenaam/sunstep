class_name ValleyBrook
extends Node3D
## Every stretch of water: the brook, the tarn, the streams and the waterfalls
## that drop off the islands.

const WATER_LEVEL := ValleyGround.BROOK_LEVEL
const CLOUD_LEVEL := -45.0
const WATER := preload("res://shaders/brook.gdshader")
const FALL := preload("res://shaders/waterfall.gdshader")
const COLUMNS := 8
const LIP_SPEED := 2.3
const GRAVITY := 9.8
## Small springs on the scenic islands: isle and the direction they run off.
const SPRINGS := {"islet_a": 2.3, "anchor": 2.5, "islet_e": 2.6, "islet_h": 0.4, "islet_i": 0.1,
	"far_a": 2.2, "far_b": 1.45, "far_d": 0.35, "far_e": 0.9, "wellspring": 1.42}

## Where water lands in the clouds, for the mist around it.
var landings := PackedVector3Array()
var _water := ShaderMaterial.new()
var _fall := ShaderMaterial.new()

func build(wellspring: EssenceLand) -> void:
	_water.shader = WATER
	_fall.shader = FALL
	var brook: Array[Vector3] = []
	var z := ValleyGround.BROOK_HEAD - 0.6
	while ValleyGround.edge_margin(Vector2(ValleyGround.river_center(z), z)) > 0.0:
		brook.push_back(Vector3(ValleyGround.river_center(z), ValleyGround.river_width(z), z))
		z += 1.0
	_stream(brook, WATER_LEVEL, 1.2, "Willow Brook")
	for i in ValleyGround.STREAMS.size():
		var stream: Dictionary = ValleyGround.STREAMS[i]
		_pond(stream.points[0], stream.level)
		_stream(_resample(stream.points), stream.level, 0.55, "Stream_%d" % i)
	for isle in ValleyGround.isles():
		if SPRINGS.has(isle.id) and isle.id != "wellspring":
			_spring(isle)
	_mist(Vector3(ValleyGround.STREAMS[0].points[-1].x, WATER_LEVEL + 0.3, -33.2))
	_water = wellspring.water
	_fall = wellspring.fall
	_spring(ValleyGround.find_isle("wellspring"))

static func nearest_water(at: Vector3) -> Vector3:
	var z := clampf(at.z, ValleyGround.BROOK_HEAD, 41.0)
	var nearest := Vector3(ValleyGround.river_center(z), WATER_LEVEL + 0.13, z)
	for stream: Dictionary in ValleyGround.STREAMS:
		for i in range(1, stream.points.size()):
			var a := Vector3(stream.points[i - 1].x, stream.level, stream.points[i - 1].z)
			var b := Vector3(stream.points[i].x, stream.level, stream.points[i].z)
			var candidate := Geometry3D.get_closest_point_to_segment(at, a, b)
			if candidate.distance_squared_to(at) < nearest.distance_squared_to(at):
				nearest = candidate
	return nearest

func _resample(points: Array) -> Array[Vector3]:
	var path: Array[Vector3] = []
	for i in points.size() - 1:
		var steps := maxi(1, roundi((points[i] as Vector3).distance_to(points[i + 1])))
		for step in steps:
			var point := (points[i] as Vector3).lerp(points[i + 1], float(step) / steps)
			if ValleyGround.edge_margin(Vector2(point.x, point.z)) <= 0.0:
				return path
			path.push_back(point)
	path.push_back(points[-1])
	return path

## A ribbon along x, half width and z. NAN as level drapes it over the ground.
func _stream(path: Array[Vector3], level: float, overlap: float, title: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_water)
	var lip := PackedVector3Array()
	var direction := Vector2.DOWN
	var along := 0.0
	var last := path.size() - 1
	for row in path.size():
		var at := Vector2(path[row].x, path[row].z)
		var ahead := path[mini(row + 1, last)] - path[maxi(row - 1, 0)]
		direction = Vector2(ahead.x, ahead.z).normalized()
		var across := Vector2(-direction.y, direction.x)
		var half := path[row].y + lerpf(0.08, overlap, clampf((last - row) / 4.0, 0.0, 1.0))
		if row > 0:
			along += at.distance_to(Vector2(path[row - 1].x, path[row - 1].z))
		for column in COLUMNS + 1:
			var u := float(column) / COLUMNS
			var point := at - across * (u * 2.0 - 1.0) * half
			if row == last:
				point = _to_lip(point, direction)
			var y := level if not is_nan(level) else ValleyGround.height(point.x, point.y) + 0.07
			var vertex := Vector3(point.x, y, point.y)
			surface.set_normal(Vector3.UP)
			surface.set_uv(Vector2(u, along))
			surface.set_uv2(Vector2((u - 0.5) * half * 2.0, along))
			surface.add_vertex(vertex)
			if row == last:
				lip.push_back(vertex)
	_weave(surface, path.size())
	_display(surface, title)
	var inland := ValleyGround.edge_margin(Vector2(path[last].x, path[last].z)) > 3.0
	_waterfall(lip, direction, WATER_LEVEL if inland else CLOUD_LEVEL, title + " waterfall")

func _to_lip(point: Vector2, direction: Vector2) -> Vector2:
	if ValleyGround.edge_margin(point) > 3.0:
		return point
	var step := -2.0
	while step < 3.0 and ValleyGround.edge_margin(point + direction * step) > 0.02:
		step += 0.1
	return point + direction * step

func _pond(point: Vector3, level: float) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_water)
	var radius := point.y + 0.5
	for i in 24:
		var turn := TAU / 24.0
		for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle(i * turn), Vector2.from_angle((i + 1) * turn)]:
			surface.set_normal(Vector3.UP)
			# Slightly off center, so the shore line of the shader stays round.
			surface.set_uv(Vector2(0.5 + corner.length() * 0.5, corner.y * radius))
			surface.set_uv2(corner * radius)
			surface.add_vertex(Vector3(point.x + corner.x * radius, level - 0.03, point.z + corner.y * radius))
	_display(surface, "Tarn")

## Where the spring of a small island comes up, and where it leaves the rim.
static func spring_course(isle: SkyIsle) -> Array[Vector2]:
	var angle: float = SPRINGS[isle.id]
	var length := isle.rim(angle) - 0.4
	var source := 3.3 if isle.id == "wellspring" else length * 0.3
	return [isle.center + Vector2.from_angle(angle) * source, isle.center + Vector2.from_angle(angle) * length]

func _spring(isle: SkyIsle) -> void:
	var course := spring_course(isle)
	var width := 1.25 if isle.id == "wellspring" else 0.45 + isle.reach * 0.055
	var path: Array[Vector3] = []
	var steps := maxi(4, roundi(course[0].distance_to(course[1])))
	for i in steps + 1:
		var part := float(i) / steps
		var point := course[0].lerp(course[1], part)
		path.push_back(Vector3(point.x, width * lerpf(0.55, 1.0, part), point.y))
	_stream(path, NAN, 0.0, "Spring_" + isle.id)

func _waterfall(lip: PackedVector3Array, direction: Vector2, floor_level: float, title: String) -> void:
	const ROWS := 16
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_fall)
	var center := (lip[0] + lip[-1]) * 0.5
	var out := Vector3(direction.x, 0.0, direction.y)
	var duration := sqrt((center.y - floor_level) * 2.0 / GRAVITY)
	var vanish := 1.0 if floor_level == CLOUD_LEVEL else 0.0
	for row in ROWS + 1:
		var part := float(row) / ROWS
		var time := duration * part
		for column in COLUMNS + 1:
			var u := float(column) / COLUMNS
			var bulge := (1.0 - pow(u * 2.0 - 1.0, 2.0)) * minf(time, 1.0) * 0.45
			var vertex := lip[column] + (lip[column] - center) * time * 0.05
			vertex += out * (LIP_SPEED * time + bulge) + Vector3.DOWN * GRAVITY * 0.5 * time * time
			# The shader scrolls in seconds, so streaks stretch as the water speeds up.
			surface.set_uv(Vector2((u - 0.5) * lip[0].distance_to(lip[-1]), time))
			surface.set_uv2(Vector2(u, part))
			surface.set_color(Color(1, 1, 1, vanish))
			surface.set_normal(out)
			surface.add_vertex(vertex)
	_weave(surface, ROWS + 1)
	_display(surface, title)
	if vanish > 0.0:
		landings.push_back(Vector3(center.x, floor_level, center.z) + out * LIP_SPEED * duration)

func _weave(surface: SurfaceTool, rows: int) -> void:
	for row in rows - 1:
		for column in COLUMNS:
			var a := row * (COLUMNS + 1) + column
			for corner in [a, a + 1, a + COLUMNS + 1, a + 1, a + COLUMNS + 2, a + COLUMNS + 1]:
				surface.add_index(corner)

func _display(surface: SurfaceTool, title: String) -> void:
	var display := MeshInstance3D.new()
	display.name = title
	display.mesh = surface.commit()
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)

func _mist(at: Vector3) -> void:
	var glow := Gradient.new()
	glow.set_color(0, Color(1, 1, 1, 0.5))
	glow.set_color(1, Color(1, 1, 1, 0.0))
	var stamp := GradientTexture2D.new()
	stamp.gradient = glow
	stamp.fill = GradientTexture2D.FILL_RADIAL
	stamp.fill_from = Vector2(0.5, 0.5)
	stamp.fill_to = Vector2(0.98, 0.5)
	stamp.width = 32
	stamp.height = 32
	var material := StandardMaterial3D.new()
	material.albedo_texture = stamp
	material.albedo_color = Color("#eafaff")
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	quad.material = material
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0)])
	var spray := CPUParticles3D.new()
	spray.name = "Waterfall mist"
	spray.mesh = quad
	spray.amount = 18
	spray.lifetime = 2.6
	spray.preprocess = 2.6
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(1.9, 0.1, 0.7)
	spray.direction = Vector3(0, 1, 0.6)
	spray.spread = 34.0
	spray.gravity = Vector3(0, 0.12, 0)
	spray.initial_velocity_min = 0.4
	spray.initial_velocity_max = 1.1
	spray.scale_amount_min = 0.7
	spray.scale_amount_max = 1.5
	spray.color_ramp = fade
	spray.visibility_range_end = 90.0
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.position = at
	add_child(spray)
