class_name Cloudscape
extends Node3D
## The sea of clouds below the islands, the clouds that drift around them and
## the mist between them. Shapes: tools/build_clouds.py.

const SEA := preload("res://shaders/cloud_sea.gdshader")
const CARD := preload("res://shaders/cloud_card.gdshader")
const LEVEL := ValleyBrook.CLOUD_LEVEL
const BANK := preload("res://shaders/air_bank.gdshader")
const CENTER := Vector3(-30.0, 0.0, 5.0)
const RADIUS := 860.0
const STRIDE := 60.0
const TOWERS := 26
const SAILS := 22

## Where the clouds of their own stand, seen from CENTER, and which shape each
## one has: the picture, mirrored or not, how solid.
var stands: Array[Transform3D] = []
var shapes := PackedColorArray()
var _drifting := Node3D.new()
var _mist: MultiMeshInstance3D
var _ground_mist: MultiMeshInstance3D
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
	_between(random, landings)
	_hollows(random)
	_cards(random)

## Clouds of their own: towers that rise from the sea, and some that sail
## between and above the far islands. The far ones come first, so that they are
## drawn first.
func _cards(random: RandomNumberGenerator) -> void:
	var clouds: Array[Vector4] = []
	for i in TOWERS:
		clouds.push_back(Vector4(random.randf_range(170.0, 560.0), (i + random.randf_range(-0.4, 0.4)) * TAU / TOWERS * 7.0, 0.0, random.randf_range(0.30, 0.52)))
	for i in SAILS:
		clouds.push_back(Vector4(random.randf_range(190.0, 500.0), (i + random.randf_range(-0.4, 0.4)) * TAU / SAILS * 5.0, random.randf_range(0.10, 0.52), random.randf_range(0.20, 0.44)))
	clouds.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.x > b.x)
	_drifting.name = "Drifting clouds"
	_drifting.position = CENTER
	add_child(_drifting)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	var card := QuadMesh.new()
	card.material = Surfaces.finish(CARD)
	batch.mesh = card
	batch.instance_count = clouds.size()
	for cloud in clouds:
		var wide := cloud.x * cloud.w
		var tall := wide * 0.5 * random.randf_range(0.85, 1.2)
		# The belly of a tower hides in the sea.
		var y := LEVEL + tall * 0.20 if cloud.z == 0.0 else cloud.z * cloud.x
		stands.push_back(Transform3D(Basis.from_scale(Vector3(wide, tall, wide)), Vector3(cos(cloud.y) * cloud.x, y, sin(cloud.y) * cloud.x)))
		shapes.push_back(Color(random.randf(), random.randf(), 1.0 if cloud.z == 0.0 else 0.92))
	for i in stands.size():
		batch.set_instance_transform(i, stands[i])
		batch.set_instance_custom_data(i, shapes[i])
	_show_batch(_drifting, batch, "Clouds").extra_cull_margin = 90.0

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

## Ground mist over the water and in the hollows, when the air is damp.
func _hollows(random: RandomNumberGenerator) -> void:
	var frames: Array[Transform3D] = []
	for i in 16:
		var z := lerpf(-28.0, 42.0, i / 15.0)
		var x := ValleyGround.river_center(z) + random.randf_range(-3.0, 3.0)
		_low_card(frames, random, Vector2(x, z), 1.0)
	for isle in ValleyGround.isles():
		if not isle.id in ValleyGround.WALKABLE or isle.id == BeyondLayout.ID:
			continue
		for i in clampi(roundi(isle.reach * 0.32), 2, 12):
			var point := isle.center + Vector2.from_angle(random.randf() * TAU) * sqrt(random.randf()) * isle.reach * 0.82
			_low_card(frames, random, point, 0.85)
	var finish := Surfaces.finish(BANK)
	finish.set_shader_parameter("opens", Vector2(4.0, 13.0))
	finish.set_shader_parameter("soft", 1.6)
	finish.set_shader_parameter("damp", 1.0)
	finish.set_shader_parameter("solid", 0.80)
	var card := QuadMesh.new()
	card.material = finish
	_ground_mist = _batch(self, frames, card, "Ground mist")
	_ground_mist.extra_cull_margin = 20.0
	_ground_mist.visibility_range_end = 220.0

func _low_card(frames: Array[Transform3D], random: RandomNumberGenerator, point: Vector2, size: float) -> void:
	var wide := random.randf_range(13.0, 22.0) * size
	frames.push_back(Transform3D(Basis.from_scale(Vector3(wide, wide * random.randf_range(0.17, 0.25), wide)),
		Vector3(point.x, ValleyGround.height(point.x, point.y) + 0.9, point.y)))

func show_mist(shown: bool) -> void:
	_misty = shown
	_mist.visible = _misty and not _away
	_ground_mist.visible = _mist.visible

## How much work a place on the sea of clouds is.
func set_detail(level: int) -> void:
	_sea_finish.set_shader_parameter("steps", [0, 3, 5][level])

## Brings the sea of clouds along to another world, or back home.
func surround(point: Vector2, away: bool) -> void:
	_away = away
	show_mist(_misty)
	position = Vector3(point.x - CENTER.x, 0.0, point.y - CENTER.z) if away else Vector3.ZERO
	_water.position = CENTER + Vector3.UP * LEVEL
	_middle = Vector2.INF
	_sea_finish.set_shader_parameter("center", point if away else Vector2(CENTER.x, CENTER.z))

func _batch(parent: Node3D, frames: Array[Transform3D], mesh: Mesh, title: String) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = frames.size()
	for i in frames.size():
		batch.set_instance_transform(i, frames[i])
	return _show_batch(parent, batch, title)

func _show_batch(parent: Node3D, batch: MultiMesh, title: String) -> MultiMeshInstance3D:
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

	# A grid that is fine around the islands and coarse towards the horizon.
	var lines := PackedFloat32Array([0.0])
	while lines[-1] < RADIUS:
		lines.push_back(lines[-1] + maxf(3.0, (lines[-1] - 150.0) * 0.14))
	var across := PackedFloat32Array()
	for i in range(lines.size() - 1, 0, -1):
		across.push_back(-lines[i])
	across.append_array(lines)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(finish)
	for z in across:
		for x in across:
			surface.set_normal(Vector3.UP)
			surface.add_vertex(Vector3(x, 0.0, z))
	var count := across.size()
	for row in count - 1:
		for i in count - 1:
			var a := row * count + i
			for corner: int in [a, a + 1, a + count, a + 1, a + count + 1, a + count]:
				surface.add_index(corner)
	var display := MeshInstance3D.new()
	display.name = "Cloud sea"
	display.mesh = surface.commit()
	display.position = CENTER + Vector3.UP * LEVEL
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.extra_cull_margin = 30.0
	_water = display
	add_child(display)
