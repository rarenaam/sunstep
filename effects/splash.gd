class_name Splash
extends Node3D
## Water that jumps up: drops in an arc and a little spray. `force` goes from 0,
## a foot in the shallows, to 1, somebody who falls in from high up.

const READY := 5
const DROP := preload("res://shaders/water_drop.gdshader")
const SPRAY := preload("res://shaders/spray.gdshader")

static var _waiting: Array[Splash] = []
static var _drop_mesh: SphereMesh
static var _spray_mesh: QuadMesh

var _drops := CPUParticles3D.new()
var _spray := CPUParticles3D.new()

static func play(at: Vector3, force: float, way := Vector3.ZERO) -> void:
	var stage := ArcaneShow.stage
	if stage == null or not stage.is_inside_tree():
		return
	_waiting.assign(_waiting.filter(func(other: Variant) -> bool: return is_instance_valid(other)))
	var splash: Splash = _waiting.pop_back() if not _waiting.is_empty() else Splash.new()
	if splash.get_parent() != stage:
		if splash.get_parent() != null:
			splash.get_parent().remove_child(splash)
		stage.add_child(splash)
	splash._start(at, clampf(force, 0.0, 1.0), way)
	stage.started.emit("splash", at)

## Drops in the look of this water, for whatever else needs them.
static func drop_mesh() -> SphereMesh:
	if _drop_mesh == null:
		_drop_mesh = SphereMesh.new()
		_drop_mesh.radius = 0.5
		_drop_mesh.height = 1.35
		_drop_mesh.radial_segments = 8
		_drop_mesh.rings = 4
		_drop_mesh.material = Surfaces.finish(DROP)
	return _drop_mesh

static func spray_mesh() -> QuadMesh:
	if _spray_mesh == null:
		_spray_mesh = QuadMesh.new()
		_spray_mesh.material = Surfaces.finish(SPRAY)
	return _spray_mesh

func _init() -> void:
	name = "Splash"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_drops.mesh = drop_mesh()
	_drops.particle_flag_align_y = true
	_drops.gravity = Vector3(0.0, -9.8, 0.0)
	_drops.lifetime = 0.95
	_spray.mesh = spray_mesh()
	_spray.gravity = Vector3(0.0, -2.2, 0.0)
	_spray.lifetime = 0.75
	var thin := Gradient.new()
	thin.set_color(0, Color(1, 1, 1, 0.55))
	thin.set_color(1, Color(1, 1, 1, 0.0))
	_spray.color_ramp = thin
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.6, 0.85))
	shrink.add_point(Vector2(1.0, 0.0))
	_drops.scale_amount_curve = shrink
	for part: CPUParticles3D in [_drops, _spray]:
		part.emitting = false
		part.one_shot = true
		part.local_coords = false
		part.explosiveness = 0.92
		part.direction = Vector3.UP
		part.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		part.emission_ring_axis = Vector3.UP
		part.emission_ring_height = 0.04
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(part)
	_drops.finished.connect(_rest)

func _start(at: Vector3, force: float, way: Vector3) -> void:
	global_position = at
	_drops.amount = roundi(lerpf(6.0, 64.0, force))
	_drops.direction = (Vector3.UP + way * 0.4).normalized()
	_drops.spread = lerpf(48.0, 30.0, force)
	_drops.initial_velocity_min = lerpf(0.9, 2.2, force)
	_drops.initial_velocity_max = lerpf(2.0, 6.2, force)
	_drops.scale_amount_min = lerpf(0.012, 0.018, force)
	_drops.scale_amount_max = lerpf(0.034, 0.066, force)
	_spray.amount = roundi(lerpf(2.0, 11.0, force))
	_spray.spread = 42.0
	_spray.initial_velocity_min = lerpf(0.3, 0.9, force)
	_spray.initial_velocity_max = lerpf(0.8, 3.0, force)
	_spray.scale_amount_min = lerpf(0.16, 0.45, force)
	_spray.scale_amount_max = lerpf(0.34, 1.10, force)
	for part: CPUParticles3D in [_drops, _spray]:
		part.emission_ring_inner_radius = lerpf(0.05, 0.22, force)
		part.emission_ring_radius = lerpf(0.14, 0.50, force)
		part.restart()
	show()

func _rest() -> void:
	hide()
	if _waiting.size() < READY:
		_waiting.append(self)
	else:
		queue_free()
