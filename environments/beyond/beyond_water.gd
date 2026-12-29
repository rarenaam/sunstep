class_name BeyondWater
extends ValleyBrook
## The pools around the circle, the two streams and the water that falls into
## the depth. The pools mirror what stands around them: a second camera below
## the water draws that picture at a part of the size.

const POOL_WATER := preload("res://shaders/beyond/mirror_pool.gdshader")
## What shows in the mirror lies on this layer as well.
const MIRROR_LAYER := 2
const CELL := 0.5

var _pool := Surfaces.finish(POOL_WATER)
var _mirror := SubViewport.new()
var _eye := Camera3D.new()
var _air: Environment
var _share := 0.0

func _init() -> void:
	_fall = _fall.duplicate()
	_fall.set_shader_parameter("deep_tint", Color("#5a4a9a"))
	_fall.set_shader_parameter("foam_tint", Color("#d9ccf2"))

func fill() -> void:
	_pools()
	for channel: Array in BeyondLayout.CHANNELS:
		var from: Vector2 = channel[0]
		var way := ((channel[1] as Vector2) - from).normalized()
		var isle := ValleyGround.find_isle(BeyondLayout.ID)
		var lip := PackedVector3Array()
		var across := Vector2(-way.y, way.x)
		for column in COLUMNS + 1:
			var point: Vector2 = BeyondLayout.CENTER + from - across * (float(column) / COLUMNS * 2.0 - 1.0) * (channel[2] + 0.12)
			while isle.margin(point) > -0.04:
				point += way * 0.1
			lip.push_back(Vector3(point.x, BeyondLayout.WATER, point.y))
		_waterfall(lip, way, CLOUD_LEVEL, "Fall")

## Water that drops from an island in the distance.
func far_fall(at: Vector3, way: Vector2, wide: float) -> void:
	var across := Vector2(-way.y, way.x)
	var lip := PackedVector3Array()
	for column in COLUMNS + 1:
		var side := across * (0.5 - float(column) / COLUMNS) * wide
		lip.push_back(at + Vector3(side.x, 0.0, side.y))
	_waterfall(lip, way, CLOUD_LEVEL, "Far fall")

func _pools() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(_pool)
	var isle := ValleyGround.find_isle(BeyondLayout.ID)
	var side := ceili(isle.reach / CELL) + 1
	for row in range(-side, side):
		for column in range(-side, side):
			var corners := [Vector2(column, row) * CELL, Vector2(column + 1, row) * CELL, Vector2(column, row + 1) * CELL, Vector2(column + 1, row + 1) * CELL]
			var near := INF
			for corner: Vector2 in corners:
				near = minf(near, BeyondLayout.pool_edge(corner))
			if near > 0.35 or isle.margin(BeyondLayout.CENTER + corners[0]) < -0.6:
				continue
			for k: int in [0, 1, 2, 1, 3, 2]:
				var p: Vector2 = corners[k]
				var flow := _flow(p)
				var way := flow.normalized() * 0.5 + Vector2.ONE * 0.5
				surface.set_color(Color(way.x, way.y, minf(flow.length(), 1.0)))
				surface.set_normal(Vector3.UP)
				var point := BeyondLayout.CENTER + p
				if isle.margin(point) < 0.0:
					point = isle.edge_point((point - isle.center).angle(), -0.03)
				surface.add_vertex(Vector3(point.x, BeyondLayout.WATER, point.y))
	_display(surface, "Pools")

func _flow(p: Vector2) -> Vector2:
	var flow := Vector2.ZERO
	for channel: Array in BeyondLayout.CHANNELS:
		var from: Vector2 = channel[0]
		var to: Vector2 = channel[1]
		var near := Geometry2D.get_closest_point_to_segment(p, from, to)
		var part := near.distance_to(from) / from.distance_to(to)
		flow += (to - from).normalized() * smoothstep(float(channel[2]) + 0.7, 0.3, p.distance_to(near)) * smoothstep(0.02, 0.55, part)
	return flow

## How large the mirror image is, as a part of the screen. 0 turns it off and
## leaves the sky in the water.
func reflect(share: float, world: Environment) -> void:
	_share = share
	_pool.set_shader_parameter("mirrored", 1.0 if share > 0.0 else 0.0)
	if share <= 0.0:
		_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if _mirror.get_parent() == null:
		_mirror.name = "Mirror"
		_mirror.positional_shadow_atlas_size = 0
		_mirror.msaa_3d = Viewport.MSAA_DISABLED
		_eye.cull_mask = 1 << (MIRROR_LAYER - 1)
		_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_mirror.add_child(_eye)
		add_child(_mirror)
	# The screen tones the picture, so its mirror image stays untouched.
	_air = world.duplicate()
	_air.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_air.tonemap_exposure = 1.0
	_air.glow_enabled = false
	_air.ssao_enabled = false
	_air.adjustment_enabled = false
	_eye.environment = _air
	_pool.set_shader_parameter("mirror", _mirror.get_texture())

func follow(world: Environment) -> void:
	if _share <= 0.0:
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var frame := camera.get_global_transform_interpolated()
	if frame.origin.y < BeyondLayout.WATER + 0.02:
		_mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var size := Vector2i((get_viewport().get_visible_rect().size * _share).max(Vector2.ONE * 64.0))
	if _mirror.size != size:
		_mirror.size = size
	# Reflected in the water and then flipped upside down, so faces keep their
	# side. The shader flips it back.
	var flip := func(way: Vector3) -> Vector3: return Vector3(way.x, -way.y, way.z)
	_eye.global_transform = Transform3D(Basis(flip.call(frame.basis.x), -flip.call(frame.basis.y), flip.call(frame.basis.z)),
		Vector3(frame.origin.x, 2.0 * BeyondLayout.WATER - frame.origin.y, frame.origin.z))
	_eye.fov = camera.fov
	_eye.near = camera.near
	_eye.far = camera.far
	_air.ambient_light_color = world.ambient_light_color
	_air.ambient_light_energy = world.ambient_light_energy
	_air.fog_density = world.fog_density
	_air.fog_light_color = world.fog_light_color
