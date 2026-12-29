class_name VioletRift
extends Node3D
## The door between Willow Run and The Beyond. It stands still and waits, unlike
## the crack that Tharser opens and closes. Until it has opened for the first
## time, nothing of it can be seen or used.

const WHIRL := preload("res://shaders/beyond/violet_rift.gdshader")
const TARGET := preload("res://scenes/interaction_target.tscn")
const HUM := preload("res://assets/audio/violet_hum.wav")
const OPEN_SOUND := preload("res://assets/audio/violet_open.wav")
const TONE := Color("#a24dff")
const MIDDLE := 1.62
const SIZE := Vector2(2.75, 3.6)
const OPENING := 2.6
## Of the rift in the Arcane library, so that it fits inside the stones.
const FILL := 1.3

var target: InteractionTarget
var watcher: Node3D
## The way it faces, in radians.
var heading := 0.0
var opened := false

var _finish := ShaderMaterial.new()
var _sheet := MeshInstance3D.new()
var _wheel := Node3D.new()
var _dust := CPUParticles3D.new()
var _spark := CPUParticles3D.new()
var _light: Lamplight
var _hum := AudioStreamPlayer3D.new()
var _bang := AudioStreamPlayer3D.new()
var _motion: Tween
var _open := 0.0
var _breach: Node3D

func setup(title: String, prompt: String, forge: BeyondForge) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_finish.shader = WHIRL
	var card := QuadMesh.new()
	card.size = SIZE * 1.28
	card.material = _finish
	_sheet.mesh = card
	_sheet.position.y = MIDDLE
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)
	_breach = ArcaneShow.borrow("rift_beyond", self)
	_sheet.visible = _breach == null
	_wheel.position.y = MIDDLE
	add_child(_wheel)
	var stones := MeshInstance3D.new()
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 11:
		var turn := i * TAU / 11.0
		var tall := 0.20 + 0.16 * fposmod(i * 0.618, 1.0)
		var tilt := Basis(Vector3.BACK, turn - PI * 0.5 + 0.35 * sin(i * 2.1)) * Basis(Vector3.UP, i * 1.3)
		surface.append_from(forge.shard(tall, tall * 0.26), 0, Transform3D(tilt, Vector3(cos(turn) * SIZE.x * 0.51, sin(turn) * SIZE.y * 0.49, 0.10 * sin(i * 3.7))))
	stones.mesh = surface.commit()
	stones.material_override = forge.amethyst()
	stones.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wheel.add_child(stones)
	_light = Lamplight.hang(self, Vector3(0.0, MIDDLE, 0.5), 3.0, 8.5, 0.0, TONE)
	_light.by_day = true
	_prepare(_dust, 34, 1.5)
	# The dust is drawn into the whirl.
	_dust.emission_ring_radius = 1.9
	_dust.emission_ring_inner_radius = 1.3
	_dust.radial_accel_min = -2.2
	_dust.radial_accel_max = -1.2
	_dust.tangential_accel_min = 1.2
	_dust.tangential_accel_max = 2.4
	_prepare(_spark, 60, 1.3)
	_spark.one_shot = true
	_spark.explosiveness = 0.92
	_spark.emission_ring_radius = 0.9
	_spark.emission_ring_inner_radius = 0.2
	_spark.radial_accel_min = 2.0
	_spark.radial_accel_max = 5.0
	_spark.initial_velocity_min = 1.0
	_spark.initial_velocity_max = 3.4
	_spark.damping_min = 1.0
	_spark.damping_max = 2.5
	for voice: AudioStreamPlayer3D in [_hum, _bang]:
		voice.bus = &"Effects"
		voice.position.y = MIDDLE
		add_child(voice)
	_hum.stream = WorldAmbience.loop(HUM)
	_hum.unit_size = 2.6
	_hum.max_distance = 22.0
	_hum.volume_db = -7.0
	_bang.stream = OPEN_SOUND
	_bang.unit_size = 14.0
	_bang.max_distance = 120.0
	target = TARGET.instantiate() as InteractionTarget
	target.title = title
	target.prompt = prompt
	target.speaker = title
	target.accent = TONE
	target.reach = 2.3
	target.position = Vector3(0.0, 1.0, 0.0)
	target.enabled = false
	add_child(target)
	hide()

func stand(at: Vector3, facing: float) -> void:
	position = at
	heading = facing
	rotation.y = facing

## Stands open at once, for a save that knows it already.
func show_open() -> void:
	opened = true
	target.enabled = true
	show()
	_dust.emitting = true
	_hum.play()
	_set_open(1.0)

## Tears open for the first time.
func unfold() -> void:
	opened = true
	show()
	_bang.play()
	_dust.emitting = true
	if _motion and _motion.is_valid():
		_motion.kill()
	_motion = create_tween()
	_motion.tween_method(_set_open, 0.0, 0.16, OPENING * 0.42).set_trans(Tween.TRANS_SINE)
	_motion.tween_callback(func() -> void:
		_spark.restart()
		_spark.emitting = true
		ArcaneShow.play("rift_opening", global_position, FILL, global_basis.x)
		surge())
	_motion.tween_method(_set_open, 0.16, 1.0, OPENING * 0.58).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	_motion.tween_callback(func() -> void:
		target.enabled = true
		_hum.play())

func close() -> void:
	if _motion and _motion.is_valid():
		_motion.kill()
	opened = false
	target.enabled = false
	_hum.stop()
	_dust.emitting = false
	_set_open(0.0)
	hide()

func surge() -> void:
	var wave := create_tween()
	wave.tween_method(_set_power, 3.4, 1.0, 1.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

func _set_open(value: float) -> void:
	_open = value
	_finish.set_shader_parameter("open", clampf(value, 0.0, 1.25))
	_wheel.scale = Vector3.ONE * maxf(0.001, value)
	if _breach != null:
		# A slit at first, that is pulled open.
		_breach.scale = Vector3(maxf(0.001, value), maxf(0.001, minf(1.0, value * 2.4) if value < 1.0 else value), maxf(0.001, value)) * FILL
	_light.light_energy = _light.strength * value

func _set_power(value: float) -> void:
	_finish.set_shader_parameter("power", value)
	ArcaneShow.shine(_breach, minf(value, 2.2))
	_light.light_energy = _light.strength * value * _open

func _process(delta: float) -> void:
	if not visible:
		return
	_wheel.rotate_object_local(Vector3.BACK, -delta * 0.35)
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	# Turns a little along with whoever looks, so it never becomes a line.
	var way := eye.global_position - global_position
	var wanted := atan2(way.x, way.z)
	if absf(angle_difference(heading, wanted)) > PI * 0.5:
		wanted += PI
	rotation.y = lerp_angle(rotation.y, heading + clampf(angle_difference(heading, wanted), -0.75, 0.75), 1.0 - exp(-3.0 * delta))

func _prepare(dust: CPUParticles3D, amount: int, seconds: float) -> void:
	var chip := SphereMesh.new()
	chip.radial_segments = 4
	chip.rings = 1
	chip.radius = 0.028
	chip.height = 0.08
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.25, 0.75, 1.6)
	chip.material = glow
	dust.mesh = chip
	dust.amount = amount
	dust.lifetime = seconds
	dust.emitting = false
	dust.position.y = MIDDLE
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	dust.emission_ring_axis = Vector3.BACK
	dust.emission_ring_height = 0.4
	dust.gravity = Vector3.ZERO
	dust.spread = 180.0
	dust.initial_velocity_max = 0.3
	dust.particle_flag_align_y = true
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 0.0))
	fade.add_point(Vector2(0.3, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	dust.scale_amount_curve = fade
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
