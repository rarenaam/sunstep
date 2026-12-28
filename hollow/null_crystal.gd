class_name NullCrystal
extends Node3D
## A dark crystal. As long as it stands, the Hollow keep coming through it.

const HEIGHT := 1.9
const SMOKE := preload("res://shaders/null_smoke.gdshader")

static var _shape: ArrayMesh

var standing := false
var _body := MeshInstance3D.new()
var _smoke := MeshInstance3D.new()
var _finish := HollowForge.finish(1.3, 0.8)
var _haze := ShaderMaterial.new()
var _light: Lamplight
var _growth := 0.0
var _speed := 0.0
var _pulse := 0.0

func _ready() -> void:
	if _shape == null:
		_shape = _forge()
	_body.mesh = _shape
	_body.material_override = _finish
	add_child(_body)
	_haze.shader = SMOKE
	var sheet := QuadMesh.new()
	sheet.size = Vector2(3.4, 17.0)
	sheet.center_offset = Vector3(0.0, 8.6, 0.0)
	_smoke.mesh = sheet
	_smoke.material_override = _haze
	_smoke.position.y = 0.4
	_smoke.extra_cull_margin = 2.0
	_smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_smoke)
	_light = Lamplight.hang(self, Vector3.UP * 1.3, 2.0, 7.0, 0.8, Color("#8f4dff"))
	_light.by_day = true
	_show()

func grow() -> void:
	standing = true

## Something comes through.
func throb() -> void:
	_pulse = 1.0

func shatter() -> void:
	standing = false
	_growth = 0.0
	_speed = 0.0
	_show()

func _process(delta: float) -> void:
	var wanted := 1.0 if standing else 0.0
	_pulse = maxf(0.0, _pulse - delta * 1.8)
	if standing and (absf(_growth - wanted) > 0.001 or absf(_speed) > 0.001):
		# Shoots up and settles like a spring.
		_speed += ((wanted - _growth) * 90.0 - _speed * 11.0) * delta
		_growth += _speed * delta
	elif not standing and _growth > 0.0:
		_growth = maxf(0.0, _growth - delta * 2.0)
	elif not standing:
		return
	_show()

func _show() -> void:
	visible = _growth > 0.01
	_body.scale = Vector3(0.6 + _growth * 0.4, maxf(0.02, _growth), 0.6 + _growth * 0.4)
	_finish.set_shader_parameter("heat", 0.75 + _pulse * 1.6)
	_haze.set_shader_parameter("strength", clampf(_growth, 0.0, 1.0))
	_light.strength = 2.0 * _growth + 2.5 * _pulse
	_light.burn(1.0)

static func _forge() -> ArrayMesh:
	var surface := HollowForge.begin()
	var random := RandomNumberGenerator.new()
	random.seed = 6113
	HollowForge.splinter(surface, Transform3D(Basis.from_euler(Vector3(0.05, 0.3, -0.04)), Vector3(0, 0.42, 0)), Vector3(0.34, 2.10, 0.30))
	for i in 7:
		var turn := i * TAU / 7.0 + random.randf_range(-0.2, 0.2)
		var lean := random.randf_range(0.30, 0.62)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var frame := Transform3D(Basis(out.cross(Vector3.UP).normalized(), -lean), out * 0.27 + Vector3.UP * 0.18)
		HollowForge.splinter(surface, frame, Vector3(0.17, random.randf_range(0.85, 1.45), 0.15), HollowForge.PLATE.lerp(HollowForge.EDGE, random.randf() * 0.6))
	# Light at the foot, where it broke through.
	for i in 5:
		var turn := i * TAU / 5.0 + 0.5
		HollowForge.splinter(surface, Transform3D(Basis(Vector3(-sin(turn), 0, cos(turn)), 0.9), Vector3(cos(turn) * 0.42, 0.05, sin(turn) * 0.42)), Vector3(0.07, 0.42, 0.06), HollowForge.LIT, 1.0)
	return surface.commit()
