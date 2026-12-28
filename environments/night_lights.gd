class_name NightLights
extends Node3D
## What keeps the night friendly: fireflies in the grass around the runner and
## a faint light from the mark. By day none of it costs anything.

@export var fireflies := 46
@export var reach := 17.0
@export var mark_strength := 0.95

var walker: Node3D
var mood: SkyMood
var _swarm := CPUParticles3D.new()
var _glow: Lamplight

func _ready() -> void:
	top_level = true
	var spark := QuadMesh.new()
	spark.size = Vector2.ONE * 0.85
	spark.material = ShaderMaterial.new()
	(spark.material as ShaderMaterial).shader = preload("res://shaders/firefly.gdshader")
	_swarm.name = "Fireflies"
	_swarm.mesh = spark
	_swarm.amount = fireflies
	_swarm.lifetime = 6.5
	_swarm.local_coords = false
	_swarm.emitting = false
	_swarm.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_swarm.emission_box_extents = Vector3(reach, 1.3, reach)
	_swarm.direction = Vector3(0.3, 0.5, 0.1)
	_swarm.spread = 180.0
	_swarm.gravity = Vector3.ZERO
	_swarm.initial_velocity_min = 0.10
	_swarm.initial_velocity_max = 0.42
	_swarm.tangential_accel_min = -0.10
	_swarm.tangential_accel_max = 0.10
	_swarm.scale_amount_min = 0.45
	_swarm.scale_amount_max = 1.1
	var tones := Gradient.new()
	tones.offsets = PackedFloat32Array([0.0, 0.6, 1.0])
	tones.colors = PackedColorArray([Color("#9ff0ff"), Color("#b7ffcf"), Color("#ffe29a")])
	_swarm.color_initial_ramp = tones
	var life := Gradient.new()
	life.offsets = PackedFloat32Array([0.0, 0.18, 0.42, 0.60, 0.82, 1.0])
	life.colors = PackedColorArray([Color(1, 1, 1, 0), Color.WHITE, Color(1, 1, 1, 0.25), Color.WHITE, Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)])
	_swarm.color_ramp = life
	_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_swarm)
	_glow = Lamplight.hang(self, Vector3(0.0, 1.5, 0.0), 0.0, 6.5, 0.0, Color("#8fc4ff"))
	_glow.remove_from_group(Lamplight.GROUP)
	_glow.light_specular = 0.2
	_glow.visible = false

func _process(_delta: float) -> void:
	if not is_instance_valid(walker) or mood == null:
		return
	var share := mood.night_share() * (1.0 - mood.gloom * 0.6)
	_glow.visible = share > 0.02
	_swarm.emitting = share > 0.15
	if not _glow.visible:
		return
	global_position = walker.get_global_transform_interpolated().origin
	_glow.light_energy = mark_strength * share
	# The swarm stays near the ground, also below a jumping runner.
	_swarm.position.y = ValleyGround.height(global_position.x, global_position.z) + 1.2 - global_position.y
