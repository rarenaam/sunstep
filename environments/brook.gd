class_name ValleyBrook
extends Node3D
## Every stretch of water: the brook, the tarn, the streams and the waterfalls
## that drop off the islands.

const WATER_LEVEL := ValleyGround.BROOK_LEVEL
const CLOUD_LEVEL := -45.0
const WATER := preload("res://shaders/brook.gdshader")
## The same without a look at what is behind it, for slower computers.
const PLAIN := preload("res://shaders/brook_plain.gdshader")
const FALL := preload("res://shaders/waterfall.gdshader")
const COLUMNS := 8
const GRID := 0.5
const RIM := 0.03
## Where the water of the tarn lands in the brook.
const PLUNGE := Vector3(14.0, WATER_LEVEL, -32.7)
const LIP_SPEED := 2.3
const GRAVITY := 9.8
## Small springs on the scenic islands: isle and the direction they run off.
const SPRINGS := {"islet_a": 2.3, "anchor": 2.5, "islet_e": 2.6, "islet_h": 0.4, "islet_i": 0.1,
	"far_a": 2.2, "far_b": 1.45, "far_d": 0.35, "far_e": 0.9, "wellspring": 1.42}

## Where water lands in the clouds, for the mist around it.
var landings := PackedVector3Array()
var _water := Surfaces.finish(WATER)
var _fall := Surfaces.finish(FALL)
var _sheets: Array[ShaderMaterial] = []

func build(wellspring: EssenceLand) -> void:
	var brook: Array[Vector3] = []
	var z := ValleyGround.BROOK_HEAD - 0.6
	while ValleyGround.edge_margin(Vector2(ValleyGround.river_center(z), z)) > 0.0:
		brook.push_back(Vector3(ValleyGround.river_center(z), ValleyGround.river_width(z), z))
		z += 1.0
	_sheet("Brook sheet", WATER_LEVEL, Rect2(4.0, ValleyGround.BROOK_HEAD - 0.5, 27.0, 80.0), 1.2, ValleyGround.brook_edge, _brook_flow)
	_stream(brook, WATER_LEVEL, 1.2, "Willow Brook", false)
	var tarn := [ValleyGround.STREAMS[0], ValleyGround.STREAMS[1]]
	_sheet("Tarn", ValleyGround.TARN_LEVEL, Rect2(7.0, -57.0, 15.0, 22.0), 0.9, _edge_of.bind(tarn), _flow_of.bind(tarn))
	var school := [ValleyGround.STREAMS[2]]
	_sheet("School stream", ValleyGround.DAWN_LEVEL, Rect2(-104.0, 26.0, 11.0, 48.0), 0.9, _edge_of.bind(school), _flow_of.bind(school))
	for i in ValleyGround.STREAMS.size():
		var stream: Dictionary = ValleyGround.STREAMS[i]
		_stream(_resample(stream.points), stream.level, 0.55, "Stream_%d" % i, false)
	for isle in ValleyGround.isles():
		if SPRINGS.has(isle.id) and isle.id != "wellspring":
			_spring(isle)
	_mist(PLUNGE)
	_sheets = [_water, wellspring.water]
	_water = wellspring.water
	_fall = wellspring.fall
	_spring(ValleyGround.find_isle("wellspring"))
	var rings := WaterRings.new()
	add_child(rings)
	rings.setup(_sheets)

## Standing water follows the ground around it: a fine grid that ends where the
## bank rises out of it, or at the edge of the island. UV holds how deep the
## water is and how far from the bank, UV2 how it flows in meters a second.
## COLOR.r fades the outer rim, COLOR.g is how much the water is churned up.
func _sheet(title: String, level: float, area: Rect2, overlap: float, edge: Callable, flow: Callable) -> void:
	var columns := ceili(area.size.x / GRID) + 1
	var rows := ceili(area.size.y / GRID) + 1
	var gaps := PackedFloat32Array()
	gaps.resize(columns * rows)
	for i in gaps.size():
		var at := area.position + Vector2(i % columns, i / columns) * GRID
		gaps[i] = edge.call(at.x, at.y)
	var isle := ValleyGround.isle_at(area.get_center())
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_water)
	var known := {}
	for row in rows - 1:
		for column in columns - 1:
			var a := row * columns + column
			var corners := [a, a + 1, a + columns, a + columns + 1]
			var near := INF
			var inland := -INF
			for index: int in corners:
				near = minf(near, gaps[index])
				inland = maxf(inland, isle.margin(area.position + Vector2(index % columns, index / columns) * GRID))
			if near > overlap or inland < RIM:
				continue
			for k: int in [0, 1, 2, 1, 3, 2]:
				var index: int = corners[k]
				if not known.has(index):
					known[index] = known.size()
					var point := area.position + Vector2(index % columns, index / columns) * GRID
					var gap := gaps[index]
					if isle.margin(point) < RIM:
						point = isle.edge_point((point - isle.center).angle(), RIM)
						gap = edge.call(point.x, point.y)
					point = _before_cliff(point, level)
					var way: Vector2 = flow.call(point.x, point.y)
					var fall := clampf(1.0 - point.distance_to(Vector2(PLUNGE.x, PLUNGE.z)) / 5.2, 0.0, 1.0) if level == WATER_LEVEL else 0.0
					var lip := 0.5 * (1.0 - smoothstep(0.0, 1.6, isle.margin(point)))
					surface.set_normal(Vector3.UP)
					surface.set_uv(Vector2(maxf(0.0, level - ValleyGround.height(point.x, point.y)), gap))
					surface.set_uv2(way)
					surface.set_color(Color(1.0 - smoothstep(overlap - 0.35, overlap, gap), maxf(fall, lip), 0.0, 1.0))
					surface.add_vertex(Vector3(point.x, level, point.y))
				surface.add_index(known[index])
	_display(surface, title)

## The tarn ends in a straight line where its water drops into the brook.
func _before_cliff(point: Vector2, level: float) -> Vector2:
	if level != ValleyGround.TARN_LEVEL:
		return point
	var course: Array = ValleyGround.STREAMS[0].points
	var end := Vector2(course[-1].x, course[-1].z)
	var way := (end - Vector2(course[-2].x, course[-2].z)).normalized()
	return point - way * maxf(0.0, (point - end).dot(way))

func _edge_of(x: float, z: float, streams: Array) -> float:
	var edge := INF
	for stream: Dictionary in streams:
		edge = minf(edge, ValleyGround.stream_edge(stream, x, z))
	return edge

func _flow_of(x: float, z: float, streams: Array) -> Vector2:
	var at := Vector2(x, z)
	var flow := Vector2.ZERO
	for stream: Dictionary in streams:
		for i in range(1, stream.points.size()):
			var a := Vector2(stream.points[i - 1].x, stream.points[i - 1].z)
			var b := Vector2(stream.points[i].x, stream.points[i].z)
			var near := Geometry2D.get_closest_point_to_segment(at, a, b)
			# It only starts to run where the pond narrows.
			var part := near.distance_to(a) / a.distance_to(b) if i == 1 else 1.0
			flow += (b - a).normalized() * part * exp(-at.distance_squared_to(near) * 0.35)
	return flow.limit_length() * 0.55

func _brook_flow(x: float, z: float) -> Vector2:
	var way := Vector2(ValleyGround.river_center(z + 0.5) - ValleyGround.river_center(z - 0.5), 1.0).normalized()
	var middle := smoothstep(0.3, -3.2, ValleyGround.brook_edge(x, z))
	var pool := smoothstep(-31.0, -24.0, z)
	var rush := 1.0 - smoothstep(0.0, 6.0, ValleyGround.edge_margin(Vector2(x, z)))
	return way * lerpf(0.18, 0.55, middle) * lerpf(0.35, 1.0, pool) * (1.0 + rush)

## How well the water is drawn: see PictureQuality. `steps` is how far it looks
## for what stands around it, to mirror that.
func set_detail(clear: bool, steps: int) -> void:
	for finish: ShaderMaterial in _sheets:
		finish.shader = WATER if clear else PLAIN
		finish.set_shader_parameter("mirror_steps", steps)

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

## A ribbon along x, half width and z, and the waterfall at its end. NAN as level
## drapes it over the ground. `seen` is off where a sheet already shows the water.
func _stream(path: Array[Vector3], level: float, overlap: float, title: String, seen: bool) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_water)
	var lip := PackedVector3Array()
	var direction := Vector2.DOWN
	var last := path.size() - 1
	for row in path.size():
		var at := Vector2(path[row].x, path[row].z)
		var ahead := path[mini(row + 1, last)] - path[maxi(row - 1, 0)]
		direction = Vector2(ahead.x, ahead.z).normalized()
		var across := Vector2(-direction.y, direction.x)
		var half := path[row].y + lerpf(0.08, overlap, clampf((last - row) / 4.0, 0.0, 1.0))
		for column in COLUMNS + 1:
			var u := float(column) / COLUMNS
			var point := at - across * (u * 2.0 - 1.0) * half
			if row == last:
				point = _to_lip(point, direction)
			var y := level if not is_nan(level) else ValleyGround.height(point.x, point.y) + 0.07
			var vertex := Vector3(point.x, y, point.y)
			surface.set_normal(Vector3.UP)
			var bank := absf(u - 0.5) * 2.0
			surface.set_uv(Vector2(0.34 * (1.0 - bank * bank), (bank - 1.0) * half))
			surface.set_uv2(direction * 0.6)
			surface.set_color(Color(1.0 - smoothstep(0.7, 1.0, bank), 0.10, 0.0, 0.0))
			surface.add_vertex(vertex)
			if row == last:
				lip.push_back(vertex)
	if seen:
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
	_stream(path, NAN, 0.0, "Spring_" + isle.id, true)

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
			# Water that falls into the clouds spreads and tears on the way.
			var vertex := lip[column] + (lip[column] - center) * time * lerpf(0.05, 0.45, vanish)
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

## Fine spray where the tarn falls into the brook.
func _mist(at: Vector3) -> void:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.95), Color(1, 1, 1, 0)])
	var spray := CPUParticles3D.new()
	spray.name = "Waterfall mist"
	spray.mesh = Splash.spray_mesh()
	spray.amount = 38
	spray.lifetime = 2.2
	spray.preprocess = 2.2
	spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	spray.emission_box_extents = Vector3(1.5, 0.05, 0.5)
	spray.direction = Vector3(0, 1, 0.5)
	spray.spread = 42.0
	spray.gravity = Vector3(0, -0.25, 0)
	spray.initial_velocity_min = 0.5
	spray.initial_velocity_max = 1.5
	spray.scale_amount_min = 0.9
	spray.scale_amount_max = 2.3
	spray.color_ramp = fade
	var drops := CPUParticles3D.new()
	drops.name = "Waterfall drops"
	drops.mesh = Splash.drop_mesh()
	drops.particle_flag_align_y = true
	drops.amount = 46
	drops.lifetime = 0.8
	drops.preprocess = 0.8
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drops.emission_box_extents = Vector3(1.5, 0.02, 0.35)
	drops.direction = Vector3(0, 1, 0.25)
	drops.spread = 48.0
	drops.gravity = Vector3(0, -9.8, 0)
	drops.initial_velocity_min = 1.4
	drops.initial_velocity_max = 3.9
	drops.scale_amount_min = 0.03
	drops.scale_amount_max = 0.085
	for part: CPUParticles3D in [spray, drops]:
		part.visibility_range_end = 90.0 if part == spray else 45.0
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.position = at
		add_child(part)
