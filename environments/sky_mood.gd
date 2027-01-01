class_name SkyMood
extends Node
## Sets the light, the sky and the air: the hour of the day, or one fixed mood
## per island for whoever prefers that. The Null can dim all of it. Shaders read
## the result through the global uniforms in shaders/air.gdshaderinc.

enum Light { CYCLE, EVENING, DAY }

const EVENING := preload("res://resources/moods/evening.tres")
const CLEAR_DAY := preload("res://resources/moods/clear_day.tres")
const NULL_NIGHT := preload("res://resources/moods/null_night.tres")
const CYCLE := preload("res://resources/day_cycle.tres")
const HOME_EVENING := preload("res://resources/moods/home.tres")
const BEYOND := preload("res://resources/moods/beyond.tres")
const CENTER := preload("res://resources/moods/center.tres")
const MEMORY := preload("res://resources/moods/memory.tres")
## The fixed light of each island. All others have evening light.
const PLACES := {
	IslandAtlas.SCHOOL: preload("res://resources/moods/morning.tres"),
	IslandAtlas.WELL: preload("res://resources/moods/golden_hour.tres")
}
const LIGHT_NAMES := ["Day and night", "Evening", "Bright day"]
## Seconds between two looks at the clock for everything but the sun itself.
const STEP := 0.25
## How much faster than normal the clock may run to catch up with friends.
const CATCH_UP := 40.0
## How pale the horizon is, from 0, deep, to 1, like the sky above it.
const HORIZON := 0.14
## Only what truly gives light glows (see the threshold in willow_run.tscn).
const GLOW := 0.8

## Places where day and night do not exist, whatever the light setting says. The
## Drift takes the light of the land a mission is made of.
var outside := {BeyondLayout.ID: BEYOND, CenterLayout.ID: CENTER, HomeLayout.ID: HOME_EVENING, NightLayout.ID: MEMORY, Drift.ID: EVENING}
## From 0, the mood of the moment, to 1, the mood of the Null.
var gloom := 0.0
var wanted := 0.0
var light := Light.CYCLE
var cycle: DayCycle = CYCLE
## Where the day is, from 0 to 1. See DayCycle.
var phase := 0.0
var hour: float:
	get: return cycle.hour_at(phase)
	set(value):
		phase = cycle.phase_at(value)
		_show()
## The clock stands still, for the Developer Tools.
var stopped := false
## Friends share one clock: that of the world outside.
var together := false
## What is shown right now.
var here: Atmosphere = EVENING
## Owen's lantern lets that one evening shine through the present: from 0 to 1.
var memory := 0.0:
	set(value):
		if value != memory:
			memory = value
			_show()
## Lightning right now, from 0 to 1. Only islands outside the day have it.
var flash := 0.0:
	set(value):
		flash = value
		if _outside():
			_show()
var _place := IslandAtlas.HOME
var _from: Atmosphere
var _change := 1.0
var _environment: Environment
var _sun: DirectionalLight3D
var _sky: ShaderMaterial
var _clock := 0.0
var _wait := 0.0

func setup(environment: Environment, sun: DirectionalLight3D) -> void:
	_environment = environment
	_sun = sun
	_sky = environment.sky.sky_material as ShaderMaterial
	for picture: String in ["sky_forms", "cloud_deck", "cloud_range"]:
		_sky.set_shader_parameter(picture, Surfaces.TEXTURES[picture])
	phase = cycle.phase_at(cycle.start_hour)
	_show()

## Changes at once, for when the runner steps out of a rift.
func arrive(place: String, value: float) -> void:
	_place = place
	_change = 1.0
	wanted = value
	gloom = value
	_show()

## Changes slowly, for whoever comes on foot.
func enter(place: String) -> void:
	if place == _place:
		return
	_from = _fixed()
	_place = place
	_change = 0.0

func choose(choice: Light) -> void:
	light = choice
	_show()

func night_share() -> float:
	return here.magic

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 3600.0)
	RenderingServer.global_shader_parameter_set(&"air_time", _clock)
	var moving := light == Light.CYCLE and not _outside()
	if light == Light.CYCLE and not stopped:
		_turn_clock(delta)
	if moving:
		_aim(cycle.light_way(hour).lerp(NULL_NIGHT.sun_place.normalized(), gloom).normalized())
	if gloom != wanted:
		gloom = move_toward(gloom, wanted, delta * 0.35)
		moving = true
	if _change < 1.0:
		_change = minf(1.0, _change + delta * 0.4)
		moving = true
	_wait -= delta
	if moving and (_wait <= 0.0 or gloom != wanted or _change < 1.0):
		_wait = STEP
		_show()

func _turn_clock(delta: float) -> void:
	var seconds := cycle.minutes * 60.0
	var step := delta / seconds
	if together:
		var behind := fposmod(fposmod(Time.get_unix_time_from_system() / seconds, 1.0) - phase, 1.0)
		# A little ahead is close enough. It would take a whole day to get there.
		if behind > 0.002 and behind < 0.995:
			step = minf(step * CATCH_UP, behind)
	phase = fposmod(phase + step, 1.0)

func _outside() -> bool:
	return outside.has(_place)

func _fixed() -> Atmosphere:
	if _outside():
		return outside[_place]
	return CLEAR_DAY if light == Light.DAY else PLACES.get(_place, EVENING)

func _show() -> void:
	var share := 1.0
	var way := Vector3.ZERO
	if light == Light.CYCLE and not _outside():
		here = cycle.mood_at(hour)
		way = cycle.light_way(hour)
		share = lerpf(cycle.light_share(hour), 1.0, gloom)
	else:
		here = _fixed()
		if _change < 1.0 and _from != null:
			here = _from.toward(here, smoothstep(0.0, 1.0, _change))
		way = here.sun_place.normalized()
	var now := here.toward(NULL_NIGHT, gloom)
	if memory > 0.0:
		now = now.toward(MEMORY, memory)
	_aim(way.lerp(NULL_NIGHT.sun_place.normalized(), gloom).normalized())
	if flash > 0.0 and _outside():
		now = now.duplicate()
		now.shade_strength *= 1.0 + flash * 0.9
		now.sky_strength *= 1.0 + flash * 0.55
	var strength := now.sun_strength / PI * share
	_sun.light_color = now.sun
	_sun.light_energy = now.sun_strength * share
	_environment.ambient_light_color = now.shade
	_environment.ambient_light_energy = now.shade_strength
	_environment.fog_light_color = now.haze.lerp(now.glow, 0.25)
	_environment.fog_density = -log(maxf(0.02, 1.0 - now.haze_amount)) / 100.0
	_environment.tonemap_exposure = now.exposure
	_environment.adjustment_contrast = now.contrast
	_environment.adjustment_saturation = now.saturation
	_environment.glow_intensity = now.bloom * GLOW
	for property: String in ["cloud_lit", "cloud_shade", "cloud_cover", "storm", "sky_strength", "stars"]:
		_sky.set_shader_parameter(property, now.get(property))
	_sky.set_shader_parameter("moon", 1.0 if light == Light.CYCLE and not _outside() and cycle.is_night(hour) else 0.0)
	_sky.set_shader_parameter("disc_share", 0.0 if _place in [BeyondLayout.ID, CenterLayout.ID, HomeLayout.ID, NightLayout.ID] else 1.0)
	_tell(&"sun_tint", _light(now.sun, strength))
	_tell(&"shade_tint", _light(now.shade, now.shade_strength))
	_tell(&"haze_tint", _light(now.haze, now.sky_strength).lerp(_paint(now.haze, now.sky_strength), HORIZON))
	_tell(&"glow_tint", _light(now.glow, now.sky_strength).lerp(_paint(now.glow, now.sky_strength), HORIZON))
	_tell(&"middle_tint", _paint(now.middle, now.sky_strength))
	_tell(&"zenith_tint", _paint(now.zenith, now.sky_strength))
	_tell(&"cloud_tint", _light(now.cloud_lit, now.sky_strength))
	_tell(&"cloud_dark", _light(now.cloud_shade, now.sky_strength))
	_tell(&"haze_traits", Vector3(_environment.fog_density, now.mist, 0.0))
	_tell(&"dampness", now.dampness)
	_tell(&"lamp_glow", now.lamp_glow)
	_tell(&"night_glow", now.magic)
	if is_inside_tree():
		get_tree().call_group(Lamplight.GROUP, &"burn", now.lamp_glow)

func _aim(way: Vector3) -> void:
	_sun.basis = Basis.looking_at(-way)
	_tell(&"sun_way", way)

func _light(color: Color, strength: float) -> Vector3:
	var linear := color.srgb_to_linear()
	return Vector3(linear.r, linear.g, linear.b) * strength

## Colors of the open sky, as the inspector shows them.
func _paint(color: Color, strength: float) -> Vector3:
	return Vector3(color.r, color.g, color.b) * strength

func _tell(name: StringName, value: Variant) -> void:
	RenderingServer.global_shader_parameter_set(name, value)
