class_name RiftGate
extends Node3D
## An opening that somebody passes through. It lies in the XY plane of the node,
## so it can stand upright or lie flat below or above a runner.

const LIGHT := preload("res://shaders/rift_gate.gdshader")
const TINT := Color("#4fa8ff")

var _finish := ShaderMaterial.new()
var _light: Lamplight
var _shards := CPUParticles3D.new()
var _sparks := CPUParticles3D.new()
var _motion: Tween

func _init() -> void:
	_finish.shader = LIGHT
	top_level = true
	hide()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.0, 2.0)
	sheet.material = _finish
	var opening := MeshInstance3D.new()
	opening.name = "Opening"
	opening.mesh = sheet
	opening.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(opening)
	_light = Lamplight.hang(self, Vector3(0, 0, 0.5), 4.5, 9.0, 0.0, TINT)
	_light.by_day = true

	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.vertex_color_use_as_albedo = true
	glow.albedo_color = Color("#9fe2ff") * 1.4
	var splinter := WorldKit.beveled_mesh(Vector3(0.10, 0.26, 0.08), 0.03)
	splinter.surface_set_material(0, glow)
	_prepare(_shards, splinter, 26, 0.55)
	# Splinters circle the opening and are drawn into it.
	_shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_shards.emission_ring_axis = Vector3.BACK
	_shards.emission_ring_height = 0.5
	_shards.radial_accel_min = -16.0
	_shards.radial_accel_max = -9.0
	_shards.tangential_accel_min = 6.0
	_shards.tangential_accel_max = 13.0
	_prepare(_sparks, splinter, 34, 0.75)
	_sparks.one_shot = true
	_sparks.explosiveness = 0.94
	_sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_sparks.emission_ring_axis = Vector3.BACK
	_sparks.emission_ring_height = 0.1
	_sparks.direction = Vector3.BACK
	_sparks.spread = 68.0
	_sparks.gravity = Vector3(0, -3.0, 0)
	_sparks.initial_velocity_min = 1.6
	_sparks.initial_velocity_max = 5.2
	_sparks.scale_amount_min = 0.15
	_sparks.scale_amount_max = 0.55

## Another traveler's rift has another color.
func paint(heart: Color, glow: Color, depths: Color) -> void:
	_finish.set_shader_parameter("heart", heart)
	_finish.set_shader_parameter("glow", glow)
	_finish.set_shader_parameter("depths", depths)
	_light.light_color = glow

func _prepare(particles: CPUParticles3D, mesh: Mesh, amount: int, seconds: float) -> void:
	particles.mesh = mesh
	particles.amount = amount
	particles.lifetime = seconds
	particles.local_coords = false
	particles.emitting = false
	particles.angle_max = 360.0
	particles.particle_flag_align_y = true
	particles.scale_amount_min = 0.25
	particles.scale_amount_max = 0.9
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.2))
	fade.add_point(Vector2(0.25, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	particles.scale_amount_curve = fade
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(particles)

## Tears open. The traveler goes along the normal, size is half the width and
## half the height of the sheet.
func unfold(at: Vector3, normal: Vector3, size: Vector2, seconds: float, window := false) -> void:
	_finish.set_shader_parameter("window", 1.0 if window else 0.0)
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.FORWARD
	global_transform = Transform3D(Basis.looking_at(normal, up), at)
	($Opening as Node3D).scale = Vector3(size.x, size.y, 1.0)
	for particles: CPUParticles3D in [_shards, _sparks]:
		particles.emission_ring_radius = size.x * 0.95
		particles.emission_ring_inner_radius = size.x * 0.55
	_shards.restart()
	_shards.emitting = true
	show()
	_move(1.0, seconds, Tween.TRANS_BACK, Tween.EASE_OUT)

func burst() -> void:
	_sparks.restart()
	_sparks.emitting = true
	var wave := create_tween()
	wave.tween_method(_set_power, 2.6, 1.0, 0.5)

func fold(seconds: float) -> void:
	_shards.emitting = false
	_move(0.0, seconds, Tween.TRANS_CUBIC, Tween.EASE_IN)
	# The last splinters may still fade.
	_motion.tween_interval(0.8)
	_motion.tween_callback(hide)

func _move(target: float, seconds: float, shape: Tween.TransitionType, ease: Tween.EaseType) -> void:
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	_motion.tween_method(_set_open, float(_finish.get_shader_parameter("open") if _finish.get_shader_parameter("open") != null else 0.0), target, seconds) \
		.set_trans(shape).set_ease(ease)

func _set_open(value: float) -> void:
	_finish.set_shader_parameter("open", clampf(value, 0.0, 1.0))
	_light.light_energy = _light.strength * value

func _set_power(value: float) -> void:
	_finish.set_shader_parameter("power", value)
	_light.light_energy = _light.strength * value
