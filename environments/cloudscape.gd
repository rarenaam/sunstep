class_name Cloudscape
extends Node3D
## The sea of clouds below the islands and the banks drifting around them.

const SEA := preload("res://shaders/cloud_sea.gdshader")
const PUFF := preload("res://shaders/cloud_puff.gdshader")
const CARD := preload("res://shaders/cloud_card.gdshader")
const LEVEL := ValleyBrook.CLOUD_LEVEL
const BANK := preload("res://shaders/air_bank.gdshader")
const CENTER := Vector3(-30.0, 0.0, 5.0)
const RADIUS := 860.0
const STRIDE := 60.0

var _drifting := Node3D.new()
var _mist: MultiMeshInstance3D
var _sea_finish: ShaderMaterial
var _water: MeshInstance3D
var _middle := Vector2.INF
var _misty := true
var _away := false

func build(landings: PackedVector3Array) -> void:
	# It jumps along to other worlds, and turns with every drawn frame.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	_banks(low)

	_between(random, landings)

	var high: Array[Transform3D] = []
	for i in 34:
		var distance := random.randf_range(170.0, 460.0)
		var angle := random.randf() * TAU
		var size := random.randf_range(0.20, 0.42) * distance
		high.push_back(Transform3D(Basis(Vector3.UP, random.randf() * TAU).scaled_local(Vector3(size, size * random.randf_range(0.30, 0.46), size)),
			Vector3(cos(angle) * distance, random.randf_range(-0.06, 0.26) * distance, sin(angle) * distance)))
	_drifting.name = "Drifting clouds"
	_drifting.position = CENTER
	add_child(_drifting)
	var card := QuadMesh.new()
	card.material = Surfaces.finish(CARD)
	var cards := _batch(_drifting, high, card, "High clouds")
	cards.extra_cull_margin = 90.0

func _process(delta: float) -> void:
	_drifting.rotate_y(delta * 0.0022)
	var eye := get_viewport().get_camera_3d() if _away else null
	if eye != null:
		_reach_for(Vector2(eye.global_position.x, eye.global_position.z))

## Some worlds are longer than the sea is wide. It moves along in steps, and
## its waves stay where they are.
func _reach_for(eye: Vector2) -> void:
	var middle := eye.snappedf(STRIDE)
	if middle == _middle:
		return
	_middle = middle
	_water.global_position = Vector3(middle.x, _water.global_position.y, middle.y)
	_sea_finish.set_shader_parameter("center", middle)

## Mist in the gaps around the islands that can be walked, below their edges.
func _between(random: RandomNumberGenerator, landings: PackedVector3Array) -> void:
	var frames: Array[Transform3D] = []
	for isle in ValleyGround.isles():
		if isle.reach < 7.5 or isle.id == BeyondLayout.ID:
			continue
		var count := clampi(roundi(isle.reach * 0.30), 3, 14)
		for i in count:
			var angle := (i + random.randf_range(-0.35, 0.35)) * TAU / count
			var at := isle.edge_point(angle, -random.randf_range(5.0, 17.0))
			var wide := random.randf_range(36.0, 62.0)
			var y := isle.lift - isle.depth * random.randf_range(0.30, 0.85)
			frames.push_back(Transform3D(Basis.from_scale(Vector3(wide, wide * random.randf_range(0.24, 0.36), wide)), Vector3(at.x, y, at.y)))
	# Spray where a waterfall reaches the clouds.
	for landing in landings:
		frames.push_back(Transform3D(Basis.from_scale(Vector3(15.0, 26.0, 15.0)), landing + Vector3.UP * 8.0))
		frames.push_back(Transform3D(Basis.from_scale(Vector3(34.0, 13.0, 34.0)), landing + Vector3.UP * 4.0))
	var card := QuadMesh.new()
	card.material = Surfaces.finish(BANK)
	_mist = _batch(self, frames, card, "Mist between the islands")
	_mist.extra_cull_margin = 60.0

func show_mist(shown: bool) -> void:
	_misty = shown
	_mist.visible = _misty and not _away

## Brings the sea of clouds along to another world, or back home.
func surround(point: Vector2, away: bool) -> void:
	_away = away
	show_mist(_misty)
	position = Vector3(point.x - CENTER.x, 0.0, point.y - CENTER.z) if away else Vector3.ZERO
	_water.position = CENTER + Vector3.UP * LEVEL
	_middle = Vector2.INF
	_sea_finish.set_shader_parameter("center", point if away else Vector2(CENTER.x, CENTER.z))

func _cloud(random: RandomNumberGenerator, distance: float, y: float, size: float) -> Transform3D:
	var angle := random.randf() * TAU
	var shape := Vector3(size * random.randf_range(1.0, 1.7), size * random.randf_range(0.55, 0.8), size)
	return Transform3D(Basis(Vector3.UP, -angle + PI * 0.5 + random.randf_range(-0.5, 0.5)).scaled_local(shape),
		Vector3(cos(angle) * distance, y, sin(angle) * distance))

func _banks(frames: Array[Transform3D]) -> void:
	var finish := Surfaces.finish(PUFF)
	finish.set_shader_parameter("sink_level", LEVEL)
	var ball := SphereMesh.new()
	ball.radius = 1.0
	ball.height = 2.0
	ball.radial_segments = 14
	ball.rings = 6
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for puff: Vector4 in [Vector4(0, 0.35, 0, 0.78), Vector4(-0.85, 0.12, 0.12, 0.58), Vector4(0.82, 0.16, -0.10, 0.62),
			Vector4(0.36, 0.30, 0.52, 0.50), Vector4(-0.38, 0.62, -0.14, 0.52), Vector4(1.42, 0.0, 0.10, 0.38), Vector4(-1.42, -0.04, -0.08, 0.36)]:
		surface.append_from(ball, 0, Transform3D(Basis.from_scale(Vector3(puff.w, puff.w * 0.86, puff.w)), Vector3(puff.x, puff.y, puff.z)))
	surface.set_material(finish)
	_batch(self, frames, surface.commit(), "Low clouds").position = CENTER

func _batch(parent: Node3D, frames: Array[Transform3D], mesh: Mesh, title: String) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = frames.size()
	for i in frames.size():
		batch.set_instance_transform(i, frames[i])
	var display := MultiMeshInstance3D.new()
	display.name = title
	display.multimesh = batch
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	return display

func _sea() -> void:
	var finish := Surfaces.finish(SEA)
	_sea_finish = finish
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
	_water = display
	add_child(display)
