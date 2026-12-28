class_name Cloudscape
extends Node3D
## The sea of clouds below the islands and the banks drifting around them.

const SEA := preload("res://shaders/cloud_sea.gdshader")
const PUFF := preload("res://shaders/cloud_puff.gdshader")
const LEVEL := ValleyBrook.CLOUD_LEVEL
const CENTER := Vector3(-30.0, 0.0, 5.0)
const RADIUS := 860.0

var _drifting := Node3D.new()
var _finishes: Array[ShaderMaterial] = []

func build(landings: PackedVector3Array) -> void:
	_sea()
	var random := RandomNumberGenerator.new()
	random.seed = 9041
	var low: Array[Transform3D] = []
	for i in 74:
		# Even spread over the disc, with larger banks towards the horizon.
		var distance := 34.0 + pow(random.randf(), 0.75) * 430.0
		var size := lerpf(8.0, 34.0, distance / 460.0) * random.randf_range(0.7, 1.3)
		low.push_back(_cloud(random, distance, LEVEL - size * 0.05, size))
	for landing in landings:
		for i in 2:
			var frame := Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled(Vector3(5.5, 3.6, 5.5)), landing)
			low.push_back(frame.translated(Vector3(i * 5.0 - 2.5, 0.6, i * 2.0)))
	_banks(self, low, "Low clouds")

	var high: Array[Transform3D] = []
	for i in 30:
		var distance := random.randf_range(190.0, 460.0)
		high.push_back(_cloud(random, distance, random.randf_range(2.0, 0.24 * distance), random.randf_range(0.05, 0.09) * distance))
	_drifting.name = "Drifting clouds"
	_drifting.position = CENTER
	add_child(_drifting)
	_banks(_drifting, high, "High clouds")

func dim(gloom: float) -> void:
	for finish in _finishes:
		finish.set_shader_parameter("gloom", gloom)

func _process(delta: float) -> void:
	_drifting.rotate_y(delta * 0.0022)

func _cloud(random: RandomNumberGenerator, distance: float, y: float, size: float) -> Transform3D:
	var angle := random.randf() * TAU
	var shape := Vector3(size * random.randf_range(1.0, 1.7), size * random.randf_range(0.55, 0.8), size)
	return Transform3D(Basis(Vector3.UP, -angle + PI * 0.5 + random.randf_range(-0.5, 0.5)).scaled_local(shape),
		Vector3(cos(angle) * distance, y, sin(angle) * distance))

func _banks(parent: Node3D, frames: Array[Transform3D], title: String) -> void:
	var finish := ShaderMaterial.new()
	finish.shader = PUFF
	_finishes.append(finish)
	finish.set_shader_parameter("sink_level", LEVEL if parent == self else -9999.0)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 12
	ball.rings = 5
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for puff: Vector4 in [Vector4(0, 0.35, 0, 0.78), Vector4(-0.85, 0.12, 0.12, 0.58), Vector4(0.82, 0.16, -0.10, 0.62),
			Vector4(0.36, 0.30, 0.52, 0.50), Vector4(-0.38, 0.62, -0.14, 0.52), Vector4(1.42, 0.0, 0.10, 0.38), Vector4(-1.42, -0.04, -0.08, 0.36)]:
		surface.append_from(ball, 0, Transform3D(Basis.from_scale(Vector3(puff.w, puff.w * 0.86, puff.w)), Vector3(puff.x, puff.y, puff.z)))
	surface.set_material(finish)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = surface.commit()
	batch.instance_count = frames.size()
	for i in frames.size():
		batch.set_instance_transform(i, frames[i])
	var display := MultiMeshInstance3D.new()
	display.name = title
	display.multimesh = batch
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent == self:
		display.position = CENTER
	parent.add_child(display)

func _sea() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 0.012
	noise.fractal_octaves = 4
	var picture := noise.get_seamless_image(256, 256)
	picture.generate_mipmaps()
	var finish := ShaderMaterial.new()
	finish.shader = SEA
	_finishes.append(finish)
	finish.set_shader_parameter("billows", ImageTexture.create_from_image(picture))
	finish.set_shader_parameter("center", Vector2(CENTER.x, CENTER.z))
	finish.set_shader_parameter("radius", RADIUS)

	const RINGS := 46
	const SLICES := 72
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	for ring in RINGS + 1:
		var distance := RADIUS * pow(float(ring) / RINGS, 1.7)
		for slice in SLICES:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(cos(slice * TAU / SLICES), 0.0, sin(slice * TAU / SLICES)) * distance)
	for ring in RINGS:
		for slice in SLICES:
			var a := ring * SLICES + slice
			var b := ring * SLICES + (slice + 1) % SLICES
			for corner in [a, a + SLICES, b, b, a + SLICES, b + SLICES]:
				surface.add_index(corner)
	var display := MeshInstance3D.new()
	display.name = "Cloud sea"
	display.mesh = surface.commit()
	display.position = CENTER + Vector3.UP * LEVEL
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.extra_cull_margin = 12.0
	add_child(display)
