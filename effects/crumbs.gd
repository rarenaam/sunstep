class_name Crumbs
extends CPUParticles3D
## Bits of ground that jump up where somebody lands.

const READY := 4
const MOST := 22
## What the ground is made of: two tints per kind.
const TINTS := {
	"grass": [Color("#8a6244"), Color("#8da14c")],
	"trail": [Color("#c9a679"), Color("#9c7c5c")],
	"stone": [Color("#aaa49e"), Color("#d9d1c5")]
}

static var _chip: ArrayMesh
static var _waiting: Array[Crumbs] = []

## `force` goes from 0, a hop, to 1, a fall that hurts.
static func play(at: Vector3, force: float, kind: String) -> void:
	var stage := ArcaneShow.stage
	if stage == null or not stage.is_inside_tree():
		return
	_waiting.assign(_waiting.filter(func(other: Variant) -> bool: return is_instance_valid(other)))
	var bits: Crumbs = _waiting.pop_back() if not _waiting.is_empty() else Crumbs.new()
	if bits.get_parent() != stage:
		if bits.get_parent() != null:
			bits.get_parent().remove_child(bits)
		stage.add_child(bits)
	bits._start(at, clampf(force, 0.0, 1.0), kind)
	stage.started.emit("crumbs", at)

func _init() -> void:
	name = "Crumbs"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mesh = _shape()
	emitting = false
	one_shot = true
	explosiveness = 1.0
	lifetime = 0.72
	local_coords = false
	direction = Vector3.UP
	spread = 62.0
	gravity = Vector3(0.0, -9.5, 0.0)
	emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	emission_ring_axis = Vector3.UP
	emission_ring_height = 0.02
	emission_ring_inner_radius = 0.08
	emission_ring_radius = 0.30
	particle_flag_rotate_y = false
	angular_velocity_min = -420.0
	angular_velocity_max = 420.0
	scale_amount_min = 0.6
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.72, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = shrink
	finished.connect(_rest)

func _start(at: Vector3, force: float, kind: String) -> void:
	global_position = at + Vector3.UP * 0.04
	amount = roundi(lerpf(8.0, MOST, force))
	initial_velocity_min = lerpf(0.8, 1.6, force)
	initial_velocity_max = lerpf(1.7, 3.9, force)
	scale_amount_max = lerpf(1.3, 2.0, force)
	var pair: Array = TINTS.get(kind, TINTS.stone)
	var mix := Gradient.new()
	mix.set_color(0, pair[0])
	mix.set_color(1, pair[1])
	color_initial_ramp = mix
	show()
	restart()

func _rest() -> void:
	hide()
	if _waiting.size() < READY:
		_waiting.append(self)
	else:
		queue_free()

## A splinter with flat sides.
static func _shape() -> ArrayMesh:
	if _chip != null:
		return _chip
	var top := [Vector3(-0.022, 0.012, -0.018), Vector3(0.026, 0.017, -0.010), Vector3(0.002, 0.010, 0.026)]
	var foot := Vector3(0.004, -0.024, 0.002)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_smooth_group(-1)
	for side: Array in [[top[0], top[1], top[2]], [top[1], top[0], foot], [top[2], top[1], foot], [top[0], top[2], foot]]:
		for corner: Vector3 in side:
			surface.add_vertex(corner)
	surface.generate_normals()
	var finish := StandardMaterial3D.new()
	finish.vertex_color_use_as_albedo = true
	finish.vertex_color_is_srgb = true
	finish.roughness = 0.95
	finish.cull_mode = BaseMaterial3D.CULL_DISABLED
	surface.set_material(finish)
	_chip = surface.commit()
	return _chip
