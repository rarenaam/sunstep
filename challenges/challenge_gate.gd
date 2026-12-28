class_name ChallengeGate
extends Node3D

const TINT := Color("#89ead5")
const GOLD := Color("#ffd484")

var _mesh := MeshInstance3D.new()
var _number := Label3D.new()
var _clock := 0.0
var _center_y := 0.0

func _ready() -> void:
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = TINT
	var hoop := TorusMesh.new()
	hoop.inner_radius = 0.44
	hoop.outer_radius = 0.52
	hoop.rings = 32
	hoop.ring_segments = 8
	_mesh.mesh = hoop
	_mesh.material_override = glow
	_mesh.rotation.x = PI * 0.5
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh)
	_number.font_size = 63
	_number.pixel_size = 0.005
	_number.outline_size = 10
	_number.modulate = GOLD
	_number.outline_modulate = Color("#183a35")
	add_child(_number)
	hide()

func point_at(at: Vector3, heading: Vector3, text: String, on_platform: bool) -> void:
	position = at + Vector3.UP * (0.50 if on_platform else 1.0)
	_center_y = position.y
	if heading.length_squared() > 0.01:
		rotation.y = atan2(heading.x, heading.z)
	_number.text = text
	show()

func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	position.y = _center_y + sin(_clock * 2.8) * 0.10
