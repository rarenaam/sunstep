class_name SkyMood
extends Node
## Dims the day where the Null comes through: sky, clouds, haze and sunlight.

const DAY := {"haze": Color(0.76, 0.875, 0.95), "shade": Color(0.74, 0.84, 1.0), "sun": Color(1.0, 0.915, 0.78)}
const NULL_DAY := {"haze": Color(0.47, 0.42, 0.60), "shade": Color(0.66, 0.63, 0.86), "sun": Color(0.86, 0.79, 0.95)}

## From 0, a clear day, to 1.
var gloom := 0.0
var wanted := 0.0
var _environment: Environment
var _sun: DirectionalLight3D
var _clouds: Cloudscape
var _shown := 0.0

func setup(environment: Environment, sun: DirectionalLight3D, clouds: Cloudscape) -> void:
	_environment = environment
	_sun = sun
	_clouds = clouds

## Changes at once, for when the runner steps out of a rift.
func jump_to(value: float) -> void:
	wanted = value
	gloom = value
	_show()

func _process(delta: float) -> void:
	if gloom == wanted and _shown == gloom:
		return
	gloom = move_toward(gloom, wanted, delta * 0.35)
	_show()

func _show() -> void:
	_shown = gloom
	_environment.fog_light_color = DAY.haze.lerp(NULL_DAY.haze, gloom)
	_environment.fog_density = lerpf(0.0015, 0.0042, gloom)
	_environment.ambient_light_color = DAY.shade.lerp(NULL_DAY.shade, gloom)
	_environment.ambient_light_energy = lerpf(0.52, 0.50, gloom)
	_sun.light_color = DAY.sun.lerp(NULL_DAY.sun, gloom)
	_sun.light_energy = lerpf(0.66, 0.44, gloom)
	(_environment.sky.sky_material as ShaderMaterial).set_shader_parameter("gloom", gloom)
	_clouds.dim(gloom)
