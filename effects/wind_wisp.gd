class_name WindWisp
extends MeshInstance3D
## A few white threads of wind around a move. They stay where the move was.

enum Kind { DASH, JUMP }

const FINISH := preload("res://shaders/wind.gdshader")
const STEPS := 16
const SECONDS := [0.42, 0.40]
## How many of a kind wait to be used again.
const READY := 4

static var _shapes := {}
static var _waiting: Array[WindWisp] = []

var _age := 0.0
var _seconds := 0.4

## `way` is where the runner goes. Without a game to show it in nothing happens.
static func play(kind: Kind, at: Vector3, way: Vector3, strength: float, size := 1.0) -> void:
	var stage := ArcaneShow.stage
	if stage == null or not stage.is_inside_tree():
		return
	_waiting.assign(_waiting.filter(func(other: Variant) -> bool: return is_instance_valid(other)))
	var wisp: WindWisp = _waiting.pop_back() if not _waiting.is_empty() else WindWisp.new()
	if wisp.get_parent() != stage:
		if wisp.get_parent() != null:
			wisp.get_parent().remove_child(wisp)
		stage.add_child(wisp)
	wisp._start(kind, at, way, strength, size)
	stage.started.emit("wind_dash" if kind == Kind.DASH else "wind_jump", at)

func _init() -> void:
	name = "Wind"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 0.5
	var finish := ShaderMaterial.new()
	finish.shader = FINISH
	material_override = finish

func _start(kind: Kind, at: Vector3, way: Vector3, strength: float, size: float) -> void:
	mesh = _shape(kind)
	_age = 0.0
	_seconds = SECONDS[kind]
	var turn := ArcaneShow.basis_along(way)
	if kind == Kind.JUMP:
		turn = Basis(Vector3.UP, randf() * TAU)
	global_transform = Transform3D(turn.scaled(Vector3.ONE * size), at)
	var finish := material_override as ShaderMaterial
	finish.set_shader_parameter("strength", strength)
	finish.set_shader_parameter("width", 0.085 if kind == Kind.DASH else 0.075)
	finish.set_shader_parameter("age", 0.0)
	show()
	set_process(true)

func _process(delta: float) -> void:
	_age += delta / _seconds
	(material_override as ShaderMaterial).set_shader_parameter("age", minf(_age, 1.0))
	if _age >= 1.0:
		hide()
		set_process(false)
		if _waiting.size() < READY:
			_waiting.append(self)
		else:
			queue_free()

static func _shape(kind: Kind) -> ArrayMesh:
	if _shapes.has(kind):
		return _shapes[kind]
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var random := RandomNumberGenerator.new()
	random.seed = 31 + kind
	var count := 8 if kind == Kind.DASH else 6
	for thread in count:
		var path := PackedVector3Array()
		var turn := (thread + random.randf_range(-0.25, 0.25)) * TAU / count
		var reach := random.randf_range(0.34, 0.62)
		var from := random.randf_range(-0.5, 0.5)
		var long := random.randf_range(1.7, 2.9)
		for i in STEPS + 1:
			var t := float(i) / STEPS
			if kind == Kind.DASH:
				# Straight at first. Behind the runner the air closes again.
				var bend := turn + 0.7 * t * t
				path.append(Vector3(from + long * t, sin(bend) * reach * 1.35 * (1.0 - 0.35 * t), cos(bend) * reach * (1.0 - 0.35 * t)))
			else:
				var bend := turn + 1.9 * t
				path.append(Vector3(cos(bend), 0.0, sin(bend)) * lerpf(0.24, 0.78, sqrt(t)) + Vector3.UP * (0.06 + (0.12 + 0.16 * (thread % 3)) * t))
		_thread(surface, path, float(thread * 3 % count) / count)
	_shapes[kind] = surface.commit()
	return _shapes[kind]

static func _thread(surface: SurfaceTool, path: PackedVector3Array, late: float) -> void:
	for i in path.size() - 1:
		for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
			var k := i + corner.x
			surface.set_color(Color(late, 0.0, 0.0))
			surface.set_normal((path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]).normalized())
			surface.set_uv(Vector2(float(k) / (path.size() - 1), corner.y))
			surface.add_vertex(path[k])
