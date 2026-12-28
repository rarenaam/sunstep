class_name SunToken
extends Area3D

signal picked_up(id: String, label: String, xp: int)

enum Kind { TRAIL, LOOKOUT, SUMMIT }

@export var identifier := ""
@export var kind := Kind.TRAIL

const REWARDS := [8, 14, 22]
const NAMES := ["Trail Sun", "Lookout Sun", "Summit Sun"]
const TONES := [Color("#ffd77c"), Color("#ffb166"), Color("#fff0b0")]
static var _meshes: Dictionary = {}

var runner: SunskipRunner
var progress: ParkourProgress
var _model := Node3D.new()
var _time := 0.0
var _collecting := false

func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	monitorable = false
	var collider := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.53
	collider.shape = shape
	add_child(collider)
	add_child(_model)
	_make_sun()
	_time = global_position.x * 0.63 + global_position.z * 0.17
	body_entered.connect(_on_body)

func _process(delta: float) -> void:
	if _collecting or not is_instance_valid(runner):
		return
	var near := global_position.distance_squared_to(runner.global_position) < 2250.0
	_model.visible = near
	if near:
		_time += delta
		_model.rotation.y = _time * 1.85
		_model.position.y = sin(_time * 2.8) * 0.12

func _make_sun() -> void:
	if not _meshes.has(kind):
		var center := SphereMesh.new()
		center.radius = 0.21
		center.height = 0.42
		center.radial_segments = 14
		center.rings = 7
		var frame := TorusMesh.new()
		frame.inner_radius = 0.305
		frame.outer_radius = 0.355
		frame.rings = 24
		frame.ring_segments = 7
		var ray := WorldKit.beveled_mesh(Vector3(0.052, 0.095, 0.055), 0.023)
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		tool.append_from(center,0,Transform3D(Basis.from_scale(Vector3(1,1,.32)),Vector3.ZERO))
		tool.append_from(frame,0,Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO))
		for i in 8:
			var angle := i * TAU / 8.0
			var point := Vector3(-sin(angle), cos(angle), 0.0) * 0.43
			tool.append_from(ray,0,Transform3D(Basis(Vector3.BACK,angle),point))
		tool.set_material(_material(TONES[kind]))
		_meshes[kind] = tool.commit()
	var display := MeshInstance3D.new()
	display.mesh = _meshes[kind]
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_model.add_child(display)
	Lamplight.hang(self, Vector3.ZERO, 0.0, 0.1, 0.36, TONES[kind]).by_day = true

func _material(tint: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.albedo_color = tint
	finish.roughness = 0.38
	finish.emission_enabled = true
	finish.emission = tint
	finish.emission_energy_multiplier = 0.72
	return finish

func _on_body(body: Node3D) -> void:
	if body != runner or _collecting or not progress.collect(identifier, REWARDS[kind]):
		return
	_collecting = true
	set_deferred("monitoring", false)
	picked_up.emit(identifier, NAMES[kind], REWARDS[kind])
	var spin := create_tween().set_parallel(true)
	spin.tween_property(_model, "position:y", 0.86, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	spin.tween_property(_model, "rotation:y", _model.rotation.y + TAU, 0.32)
	spin.tween_property(_model, "scale", Vector3.ZERO, 0.32).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	spin.chain().tween_callback(queue_free)
