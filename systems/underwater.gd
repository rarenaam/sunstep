class_name UnderwaterView
extends ColorRect
## How it looks and sounds with the camera below the surface: blue and dim
## further away, a picture that sways a little, and everything muffled.

const LOOK := preload("res://shaders/underwater.gdshader")
const HUM := preload("res://assets/audio/under_water.wav")
const OPEN_HZ := 20500.0
const MUFFLED_HZ := 720.0

var inside := false
var _camera: FollowCamera
var _settings: SunskipPreferences
var _copy := BackBufferCopy.new()
var _finish := ShaderMaterial.new()
var _muffle := AudioEffectLowPassFilter.new()
var _hum := AudioStreamPlayer.new()
var _share := 0.0

func setup(camera: FollowCamera, settings: SunskipPreferences) -> void:
	_camera = camera
	_settings = settings
	_finish.shader = LOOK
	material = _finish
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_copy.show_behind_parent = true
	add_child(_copy)
	_hum.stream = WorldAmbience.loop(HUM)
	_hum.bus = &"Ambience"
	_hum.volume_db = -60.0
	add_child(_hum)
	_muffle.cutoff_hz = OPEN_HZ
	AudioServer.add_bus_effect(0, _muffle)
	_mute(false)
	hide()

func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"water_eye", Vector4.ZERO)
	if _index() >= 0:
		AudioServer.remove_bus_effect(0, _index())

func _process(delta: float) -> void:
	if _camera == null:
		return
	look(_camera.view.global_position)
	_share = move_toward(_share, 1.0 if inside else 0.0, delta * (7.0 if inside else 5.0))
	_mute(_share > 0.01)
	_muffle.cutoff_hz = OPEN_HZ * pow(MUFFLED_HZ / OPEN_HZ, smoothstep(0.0, 1.0, _share))
	if _share > 0.01 and not _hum.playing:
		_hum.play()
	elif _share <= 0.01 and _hum.playing:
		_hum.stop()
	_hum.volume_db = lerpf(-50.0, -13.0, _share)

## Tells every shader whether the eye is in the water, and how high it stands.
func look(eye: Vector3) -> void:
	var sunk := WaterMap.depth(eye)
	inside = sunk > 0.0
	RenderingServer.global_shader_parameter_set(&"water_eye", Vector4(1.0 if inside else 0.0, eye.y + sunk, 0.0, 0.0))
	visible = inside
	_finish.set_shader_parameter("sway", 1.0 if _settings == null or _settings.motion else 0.0)

func _mute(on: bool) -> void:
	var index := _index()
	if index >= 0 and AudioServer.is_bus_effect_enabled(0, index) != on:
		AudioServer.set_bus_effect_enabled(0, index, on)

func _index() -> int:
	for i in AudioServer.get_bus_effect_count(0):
		if AudioServer.get_bus_effect(0, i) == _muffle:
			return i
	return -1
