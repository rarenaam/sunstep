class_name BeyondGarden
extends Node3D
## Everything that grows in The Beyond, the crystals, and the rocks that no
## longer care about falling.

const LAND := preload("res://shaders/beyond/beyond_ground.gdshader")
const TREES := [
	# Place, turn, size, which tree, which color.
	[Vector2(-8.6, 17.2), 0.3, 1.18, 0, "plum"], [Vector2(10.6, 15.4), 2.3, 0.95, 1, "rose"],
	[Vector2(-14.6, -7.0), 1.1, 1.25, 1, "plum"], [Vector2(13.8, -10.2), 3.6, 1.30, 0, "dusk"],
	[Vector2(-18.6, 6.9), 4.4, 0.90, 0, "rose"], [Vector2(18.8, 9.2), 5.2, 1.0, 1, "plum"],
	[Vector2(-5.9, -18.0), 0.9, 1.05, 0, "dusk"], [Vector2(8.2, -18.2), 2.8, 0.88, 1, "rose"]
]
const ROCKS := [
	# Place and height, size.
	[Vector3(-10.5, 13.0, -13.5), 1.5], [Vector3(11.5, 15.5, -15.0), 1.9], [Vector3(-17.5, 11.5, 3.5), 1.2], [Vector3(16.5, 12.4, 2.5), 1.35],
	[Vector3(-27.5, 5.0, 11.0), 2.8], [Vector3(29.0, 7.5, 13.5), 2.3], [Vector3(-30.0, 9.5, -12.0), 3.4], [Vector3(31.0, 3.0, -14.0), 3.8],
	[Vector3(4.5, 17.5, -22.0), 1.5], [Vector3(-6.5, 19.0, -27.0), 2.2], [Vector3(-13.0, 10.2, 19.5), 0.9], [Vector3(13.5, 10.5, 19.0), 1.0],
	[Vector3(-2.6, 13.6, -14.5), 0.7], [Vector3(6.6, 11.4, -13.5), 0.55]
]

var forge: BeyondForge
var _random := RandomNumberGenerator.new()
var _floating: Array[Node3D] = []
var _rest := PackedVector3Array()
var _clock := 0.0

func build(shapes: BeyondForge) -> void:
	forge = shapes
	_random.seed = 4417
	_trees()
	_plants()
	_loose_rocks()

func _process(delta: float) -> void:
	_clock += delta
	for i in _floating.size():
		var rock := _floating[i]
		rock.position = _rest[i] + Vector3.UP * sin(_clock * 0.32 + i * 1.7) * 0.32
		rock.rotation.y += delta * 0.02 * (1.0 if i % 2 == 0 else -1.0)

func _trees() -> void:
	var kinds := [forge.twisted_tree(0.55, 5.0), forge.twisted_tree(-0.48, 5.6)]
	var hanging: Array[Transform3D] = []
	var crowns := {}
	for tree: Array in TREES:
		var kind: Dictionary = kinds[tree[3]]
		var key := "%d%s" % [tree[3], tree[4]]
		if not crowns.has(key):
			crowns[key] = [forge.twisted_crown(kind.tips, tree[4]), forge.twisted_crown(kind.tips, tree[4], true)]
		var frame := Transform3D(Basis(Vector3.UP, tree[1]).scaled(Vector3.ONE * tree[2]), BeyondLayout.at(tree[0]))
		var trunk := _show(kind.trunk, frame, "Trunk")
		trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_show(crowns[key][0], frame, "Crown")
		_show(crowns[key][1], frame, "Crown shadow").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for i in kind.tips.size():
			if i % 2 == 0:
				hanging.push_back(Transform3D(Basis(Vector3.UP, i * 1.3).scaled(Vector3.ONE * _random.randf_range(0.7, 1.15)), frame * (kind.tips[i] - Vector3.UP * 0.12)))
		var shape := CylinderShape3D.new()
		shape.radius = 0.42 * tree[2]
		shape.height = 3.0
		WorldKit.collider(self, shape, frame.origin + Vector3.UP * 1.3)
	_batch(forge.strands(), hanging, "Strands", 46.0)

func _plants() -> void:
	var fern := forge.star_fern(1.0, 13, Color(0.13, 0.09, 0.22, 0.10), Color(0.42, 0.26, 0.74, 0.60))
	var great := forge.star_fern(2.0, 17, Color(0.12, 0.08, 0.20, 0.10), Color(0.60, 0.30, 0.76, 0.62))
	var flower := forge.moon_flowers(Color(0.46, 0.34, 0.92), Color(1.0, 0.72, 0.42))
	var rose := forge.moon_flowers(Color(0.84, 0.32, 0.78), Color(1.0, 0.86, 0.96))
	var cap := forge.lamp_caps()
	var frames := {"fern": [], "great": [], "flower": [], "rose": [], "cap": [], "small": [], "large": [], "rock": []}
	# The large ones have a place of their own, around the view of the circle.
	for spot: Array in [[Vector2(-4.2, 18.6), 0.8], [Vector2(4.6, 18.4), 0.85], [Vector2(-10.6, 11.6), 1.1], [Vector2(12.4, 11.6), 1.05], [Vector2(-14.4, 5.6), 1.0],
			[Vector2(13.7, 6.8), 0.9], [Vector2(-10.4, -10.4), 1.1], [Vector2(11.0, -9.0), 1.0], [Vector2(-19.6, -1.6), 1.0], [Vector2(19.0, 1.6), 1.0], [Vector2(-15.2, 14.0), 1.0], [Vector2(5.0, -16.4), 0.8]]:
		frames.great.push_back(_frame(spot[0], spot[1]))
	for spot: Array in [[Vector2(-6.0, 15.3), 0.8], [Vector2(7.6, 14.2), 0.9], [Vector2(-15.8, 11.2), 1.5], [Vector2(16.6, 6.0), 1.4], [Vector2(-12.2, -11.8), 1.7], [Vector2(15.6, -12.6), 1.6], [Vector2(-20.4, 1.8), 1.3], [Vector2(3.2, -19.6), 1.4], [Vector2(20.4, -2.2), 1.2]]:
		frames.large.push_back(_frame(spot[0], spot[1]))
		var shape := CylinderShape3D.new()
		shape.radius = 0.42 * spot[1]
		shape.height = 1.4
		WorldKit.collider(self, shape, BeyondLayout.at(spot[0], 0.6))
	for i in 900:
		var p := Vector2.from_angle(i * 2.39996) * (7.6 + 18.2 * sqrt(i / 900.0))
		p += Vector2(_random.randf_range(-0.7, 0.7), _random.randf_range(-0.7, 0.7))
		var kind: String = ["fern", "flower", "rose", "cap", "flower", "small", "rose", "rock"][i % 8]
		# Flowers stand in drifts, not evenly.
		var drift := 0.5 + 0.5 * sin(p.x * 0.55 + 1.7) * cos(p.y * 0.48 - 0.6)
		if _random.randf() > lerpf(0.15, 0.85, drift) or not BeyondLayout.open_ground(p, 0.25):
			continue
		frames[kind].push_back(_frame(p, _random.randf_range(0.65, 1.3)))
	_batch(fern, frames.fern, "Ferns", 40.0)
	_batch(great, frames.great, "Star ferns", 0.0)
	_batch(flower, frames.flower, "Moon flowers", 30.0)
	_batch(rose, frames.rose, "Rose flowers", 30.0)
	_batch(cap, frames.cap, "Lamp caps", 26.0)
	_batch(forge.crystals(0.42, 5), frames.small, "Small crystals", 36.0)
	_batch(forge.crystals(1.5, 9), frames.large, "Large crystals", 0.0)
	_batch(forge.rock(), frames.rock, "Rocks", 0.0).layers = 1 | BeyondWater.MIRROR_LAYER

func _loose_rocks() -> void:
	var shard := forge.crystals(0.55, 6)
	var fern := forge.star_fern(0.8, 8, Color(0.10, 0.09, 0.26, 0.10), Color(0.38, 0.22, 0.86, 0.75))
	for i in ROCKS.size():
		var at: Vector3 = ROCKS[i][0]
		var size: float = ROCKS[i][1]
		var rock := Node3D.new()
		rock.name = "Loose rock %d" % i
		rock.position = Vector3(BeyondLayout.CENTER.x + at.x, at.y, BeyondLayout.CENTER.y + at.z)
		rock.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(rock)
		WorldKit.piece(rock, forge.loose_rock(Vector3(size, size * 1.35, size * 0.86)), Vector3.ZERO, BeyondForge.BLACK_STONE)
		WorldKit.moss(rock, Vector3.UP * size * 0.12, Vector2(size * 1.5, size * 1.25), 0.05)
		WorldKit.bake_blocks(rock, null, 100.0)
		_show(shard if i % 2 == 0 else fern, Transform3D(Basis.from_scale(Vector3.ONE * size * 0.6), Vector3(size * 0.2, size * 0.10, 0.0)), "Growth", rock)
		_floating.push_back(rock)
		_rest.push_back(rock.position)

func _frame(p: Vector2, size: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), BeyondLayout.at(p, -0.02))

func _show(mesh: Mesh, frame: Transform3D, title: String, parent: Node3D = self) -> MeshInstance3D:
	var display := MeshInstance3D.new()
	display.name = title
	display.mesh = mesh
	display.transform = frame
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(display)
	return display

func _batch(mesh: Mesh, frames: Array, title: String, reach: float) -> MultiMeshInstance3D:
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
	display.extra_cull_margin = 0.6
	if reach > 0.0:
		display.visibility_range_end = reach
	add_child(display)
	return display
