class_name SkyRift
extends Node3D
## Tharser's crack in time, with splinters of sky stone circling it.

const LIGHT := preload("res://shaders/rift.gdshader")

var _finish := ShaderMaterial.new()
var _shards := MeshInstance3D.new()
var _light: Lamplight
var _width: Tween
## The fracture from the Arcane library. The crack drawn here is only for when
## there is none.
var _breach: Node3D
const SIZE := 1.62

func _ready() -> void:
	_finish.shader = LIGHT
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.9, 4.4)
	sheet.material = _finish
	var crack := MeshInstance3D.new()
	crack.mesh = sheet
	crack.position.y = 2.25
	crack.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	crack.extra_cull_margin = 1.5
	add_child(crack)

	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var splinter := WorldKit.beveled_mesh(Vector3(0.16, 0.34, 0.13), 0.05)
	for i in 9:
		var turn := i * TAU / 9.0
		var tilt := Basis.from_euler(Vector3(i * 1.3, turn, i * 0.7))
		surface.append_from(splinter, 0, Transform3D(tilt, Vector3(cos(turn) * 1.35, 0.5 + fposmod(i * 1.37, 3.6), sin(turn) * 1.35)))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color("#8fdcff") * 1.3
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	surface.set_material(glow)
	_shards.mesh = surface.commit()
	_shards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shards)
	_light = Lamplight.hang(self, Vector3(0.0, 2.1, 0.0), 2.6, 7.5, 0.0, Color("#3f9dff"))
	_light.by_day = true
	_breach = ArcaneShow.borrow("rift_tharser", self)
	if _breach != null:
		_breach.scale = Vector3.ONE * SIZE
		crack.hide()
		_shards.hide()

func _process(delta: float) -> void:
	_shards.rotate_y(delta * 0.5)
	var eye := get_viewport().get_camera_3d()
	if _breach == null or eye == null or not is_visible_in_tree():
		return
	# Whoever looks always sees into it, never along its edge.
	var way := eye.global_position - global_position
	_breach.global_rotation.y = lerp_angle(_breach.global_rotation.y, atan2(way.x, way.z), 1.0 - exp(-6.0 * delta))

func surge() -> void:
	var wave := create_tween()
	wave.tween_method(_set_power, 3.0, 1.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)

## Opens or closes the crack, for when Tharser moves on.
func set_width(target: float, seconds: float) -> void:
	if _width != null and _width.is_valid():
		_width.kill()
	if seconds <= 0.0:
		_set_presence(target)
		return
	_width = create_tween()
	_width.tween_method(_set_presence, 1.0 - target, target, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

func _set_presence(value: float) -> void:
	_finish.set_shader_parameter("presence", value)
	_shards.scale = Vector3.ONE * maxf(value, 0.001)
	if _breach != null:
		_breach.scale = Vector3(maxf(value, 0.001), lerpf(0.25, 1.0, value), maxf(value, 0.001)) * SIZE
		_breach.visible = value > 0.01
	_light.light_energy = _light.strength * value

func _set_power(value: float) -> void:
	_finish.set_shader_parameter("power", value)
	ArcaneShow.shine(_breach, minf(value, 2.2))
	_light.light_energy = _light.strength * value
