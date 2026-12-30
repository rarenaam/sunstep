class_name HollowSparks
extends Node3D
## What is left of the Hollow when they fall: a cloud of splinters, and the
## Essence they drank, on its way back to the well.

const WISPS := 60
const FLIGHT := 1.15

var well := Vector3.ZERO
## Splinters of the Ashborn instead, with fire in them.
var ash := false
var _bursts: Array[CPUParticles3D] = []
var _next := 0
var _batch := MultiMesh.new()
var _paths: Array[Array] = []
var _shown := 0

func _ready() -> void:
	var splinter := HollowForge.begin()
	HollowForge.splinter(splinter, Transform3D.IDENTITY, Vector3(0.09, 0.40, 0.07), HollowForge.PLATE, 0.35, 4)
	var finish := HollowForge.finish(0.8, 0.3)
	finish.set_shader_parameter("heat", 1.2)
	finish.set_shader_parameter("scrap", true)
	if ash:
		finish.set_shader_parameter("null_light", HollowCreature.FIRE)
		finish.set_shader_parameter("null_core", HollowCreature.FIRE_CORE)
	splinter.set_material(finish)
	var shape := splinter.commit()
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.55, 0.8))
	shrink.add_point(Vector2(1.0, 0.0))
	for i in 8:
		var cloud := CPUParticles3D.new()
		cloud.mesh = shape
		cloud.emitting = false
		cloud.one_shot = true
		cloud.amount = 22
		cloud.lifetime = 0.75
		cloud.explosiveness = 0.96
		cloud.local_coords = false
		cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		cloud.emission_sphere_radius = 0.26
		cloud.direction = Vector3.UP
		cloud.spread = 180.0
		cloud.initial_velocity_min = 2.4
		cloud.initial_velocity_max = 7.5
		cloud.gravity = Vector3(0, -7.0, 0)
		cloud.damping_min = 2.0
		cloud.damping_max = 5.0
		cloud.particle_flag_align_y = true
		cloud.scale_amount_curve = shrink
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cloud)
		_bursts.append(cloud)

	var drop := HollowForge.begin()
	HollowForge.splinter(drop, Transform3D.IDENTITY, Vector3(0.09, 0.34, 0.09), Color.WHITE)
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color("#8fe8ff")
	drop.set_material(light)
	_batch.transform_format = MultiMesh.TRANSFORM_3D
	_batch.mesh = drop.commit()
	_batch.instance_count = WISPS
	_batch.visible_instance_count = 0
	var display := MultiMeshInstance3D.new()
	display.multimesh = _batch
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.custom_aabb = AABB(Vector3(-90, -40, -90) + Vector3(Wellspring.WELL.x, 0, Wellspring.WELL.y), Vector3(180, 100, 180))
	add_child(display)

func burst(at: Vector3, size: float) -> void:
	var cloud := _bursts[_next]
	_next = (_next + 1) % _bursts.size()
	cloud.position = at
	cloud.scale_amount_min = 0.5 * size
	cloud.scale_amount_max = 1.25 * size
	cloud.initial_velocity_max = 5.5 + 2.0 * size
	cloud.restart()
	cloud.emitting = true

## Drops of Essence fly out, slow down and find the way home.
func release(at: Vector3, count: int) -> void:
	for i in count:
		if _paths.size() >= WISPS:
			return
		var out := Vector3(randf_range(-1, 1), randf_range(0.3, 1.4), randf_range(-1, 1)).normalized() * randf_range(2.0, 4.2)
		_paths.append([at, at + out, -0.05 * i])

func _process(delta: float) -> void:
	if _paths.is_empty() and _shown == 0:
		return
	var index := 0
	var view := get_viewport().get_camera_3d()
	for path in _paths:
		path[2] += delta / FLIGHT
		var part := clampf(path[2], 0.0, 1.0)
		var place := _along(path, part)
		var ahead := _along(path, minf(1.0, part + 0.03)) - place
		var frame := Basis.IDENTITY
		if ahead.length_squared() > 0.0001:
			frame = Basis(Quaternion(Vector3.UP, ahead.normalized()))
		var size := smoothstep(0.0, 0.15, path[2]) * (1.0 - smoothstep(0.93, 1.0, part) * 0.7)
		if view != null:
			# Close to the camera a drop would cover half the screen.
			size *= smoothstep(1.0, 3.0, view.global_position.distance_to(place))
		_batch.set_instance_transform(index, Transform3D(frame.scaled_local(Vector3.ONE * maxf(size, 0.001)), place))
		index += 1
	_batch.visible_instance_count = index
	_shown = index
	_paths = _paths.filter(func(path: Array) -> bool: return path[2] < 1.0)

func _along(path: Array, part: float) -> Vector3:
	var pull := part * part
	return (path[0] as Vector3).lerp(path[1], 1.0 - (1.0 - part) * (1.0 - part)).lerp(well, pull * part)
