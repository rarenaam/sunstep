class_name SkyMood
extends Node
## Sets the light, the sky and the air for the place the runner is in, and lets
## the Null dim them. Shaders read the result through the global uniforms in
## shaders/air.gdshaderinc.

const EVENING := preload("res://resources/moods/evening.tres")
const CLEAR_DAY := preload("res://resources/moods/clear_day.tres")
const NULL_NIGHT := preload("res://resources/moods/null_night.tres")
## The light of each island. A new island only needs a line here.
const PLACES := {
	TutorialJourney.HOME: EVENING,
	TutorialJourney.SCHOOL: preload("res://resources/moods/morning.tres"),
	TutorialJourney.WELL: preload("res://resources/moods/golden_hour.tres")
}

## From 0, the mood of the place itself, to 1, the mood of the Null.
var gloom := 0.0
var wanted := 0.0
var here: Atmosphere = EVENING
## Bright midday light everywhere, for whoever prefers that.
var by_day := false
var _environment: Environment
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _shown := -1.0
var _clock := 0.0

func setup(environment: Environment, sun: DirectionalLight3D) -> void:
	_environment = environment
	_sun = sun
	_sky = environment.sky.sky_material as ShaderMaterial
	_sky.set_shader_parameter("sky_forms", Surfaces.TEXTURES.sky_forms)
	_show()

## Changes at once, for when the runner steps out of a rift.
func arrive(place: String, value: float) -> void:
	here = CLEAR_DAY if by_day else PLACES.get(place, EVENING)
	wanted = value
	gloom = value
	_show()

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 3600.0)
	RenderingServer.global_shader_parameter_set(&"air_time", _clock)
	if gloom == wanted and _shown == gloom:
		return
	gloom = move_toward(gloom, wanted, delta * 0.35)
	_show()

func _show() -> void:
	_shown = gloom
	var now := here.toward(NULL_NIGHT, gloom)
	var way := now.sun_place.normalized()
	var strength := now.sun_strength / PI
	_sun.basis = Basis.looking_at(-way)
	_sun.light_color = now.sun
	_sun.light_energy = now.sun_strength
	_environment.ambient_light_color = now.shade
	_environment.ambient_light_energy = now.shade_strength
	_environment.fog_light_color = now.haze.lerp(now.glow, 0.25)
	_environment.fog_density = -log(maxf(0.02, 1.0 - now.haze_amount)) / 100.0
	_environment.tonemap_exposure = now.exposure
	_environment.adjustment_contrast = now.contrast
	_environment.adjustment_saturation = now.saturation
	_environment.glow_intensity = now.bloom
	for property: String in ["zenith", "middle", "cloud_lit", "cloud_shade", "cloud_cover", "storm", "sky_strength"]:
		_sky.set_shader_parameter(property, now.get(property))
	_tell(&"sun_way", way)
	_tell(&"sun_tint", _light(now.sun, strength))
	_tell(&"shade_tint", _light(now.shade, now.shade_strength))
	_tell(&"haze_tint", _light(now.haze, now.sky_strength))
	_tell(&"glow_tint", _light(now.glow, now.sky_strength))
	_tell(&"cloud_tint", _light(now.cloud_lit, now.sky_strength))
	_tell(&"cloud_dark", _light(now.cloud_shade, now.sky_strength))
	_tell(&"haze_traits", Vector3(_environment.fog_density, now.mist, 0.0))
	_tell(&"dampness", now.dampness)
	_tell(&"lamp_glow", now.lamp_glow)
	if is_inside_tree():
		get_tree().call_group(Lamplight.GROUP, &"burn", now.lamp_glow)

func _light(color: Color, strength: float) -> Vector3:
	var linear := color.srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b) * strength

func _tell(name: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(name, value)
