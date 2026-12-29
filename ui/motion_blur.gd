class_name MotionBlur
extends ColorRect
## Blur from movement, worked out from how the camera itself moves. It costs
## nothing while the picture stands still or the setting is off.

const BLUR := preload("res://shaders/motion_blur.gdshader")
const NAMES := ["Off", "Subtle", "Strong"]
## The part of a sixtieth of a second that the picture smears, per setting.
const SHUTTER := [0.0, 0.45, 0.95]
const LONGEST := 0.045

var _camera: FollowCamera
var _runner: SunskipRunner
var _settings: SunskipPreferences
var _finish := ShaderMaterial.new()
var _last := Basis.IDENTITY
var _slide := Vector2.ZERO
var _rush := 0.0

func setup(camera: FollowCamera, runner: SunskipRunner, settings: SunskipPreferences) -> void:
	_camera = camera
	_runner = runner
	_settings = settings
	_finish.shader = BLUR
	material = _finish
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func _process(delta: float) -> void:
	if _camera == null:
		return
	var view := _camera.view
	var basis_now := view.global_basis
	var turn := _last.inverse() * basis_now
	_last = basis_now
	var shutter: float = SHUTTER[_settings.blur] if _settings.motion and not get_tree().paused else 0.0
	if shutter <= 0.0 or delta <= 0.0:
		_slide = Vector2.ZERO
		_rush = 0.0
		hide()
		return
	# The same smear at every frame rate: as if a frame took a sixtieth.
	var angles := turn.get_euler() / delta / 60.0
	var tall := deg_to_rad(view.fov)
	var shape := size.x / maxf(size.y, 1.0)
	var slide := Vector2(angles.y / (tall * shape), angles.x / tall) * shutter
	if slide.length() > 0.5:
		# A cut to another place is no movement.
		slide = Vector2.ZERO
	_slide = _slide.lerp(slide.limit_length(LONGEST), 1.0 - exp(-30.0 * delta))
	var ahead := maxf(0.0, _runner.velocity.dot(-basis_now.z)) if _camera.shot_share <= 0.0 else 0.0
	_rush = lerpf(_rush, smoothstep(6.0, 17.0, ahead) * 0.075 * shutter, 1.0 - exp(-7.0 * delta))
	visible = _slide.length() > 0.0007 or _rush > 0.002
	if not visible:
		return
	_finish.set_shader_parameter("slide", Vector2(_slide.x, -_slide.y))
	_finish.set_shader_parameter("rush", _rush)
	var middle := _runner.get_global_transform_interpolated().origin + Vector3.UP * 0.95
	var keep := Vector4(-9.0, -9.0, 0.01, 0.01)
	if not view.is_position_behind(middle):
		var at := view.unproject_position(middle) / view.get_viewport().get_visible_rect().size
		var share := 1.25 / maxf(0.5, view.global_position.distance_to(middle)) / tan(tall * 0.5) * 0.5
		keep = Vector4(at.x, at.y, share * 0.62 / shape * 1.35, share * 1.15)
	_finish.set_shader_parameter("keep", keep)
