class_name HeldThings
extends RefCounted
## Small things people carry: a lantern, a lamplighter's pole, a basket.

const BRASS := Color("#b08a4a", Surfaces.METAL)
const IRON := Color("#4c4a50", Surfaces.METAL)
const REED := Color("#b98f56", Surfaces.WOOD)
const BLUE := Color("#5fa8ff")
const LEFT_HAND := 6
const RIGHT_HAND := 9

## A lantern with a flame of Essence. It stands on its own foot.
static func lantern(parent: Node3D, at: Vector3, size := 1.0, tone := BLUE, power := 0.55) -> Node3D:
	var root := Node3D.new()
	root.name = "Lantern"
	parent.add_child(root)
	root.position = at
	root.scale = Vector3.ONE * size
	var works := Node3D.new()
	root.add_child(works)
	WorldKit.piece(works, WorldKit.round_mesh(0.075, 0.062, 0.028, 12), Vector3(0, 0.014, 0), BRASS)
	WorldKit.piece(works, WorldKit.round_mesh(0.082, 0.022, 0.06, 12), Vector3(0, 0.238, 0), BRASS)
	WorldKit.piece(works, WorldKit.round_mesh(0.018, 0.018, 0.022, 8), Vector3(0, 0.276, 0), BRASS)
	for i in 4:
		var side := Vector3(0.056, 0.0, 0.0).rotated(Vector3.UP, i * PI * 0.5 + PI * 0.25)
		WorldKit.block(works, side + Vector3.UP * 0.118, Vector3(0.010, 0.186, 0.010), IRON, 0.002)
	# The handle.
	var last := Vector3(0.045, 0.262, 0.0)
	for i in range(1, 7):
		var turn := PI * i / 6.0
		var next := Vector3(cos(turn) * 0.045, 0.262 + sin(turn) * 0.075, 0.0)
		WorldKit.beam(works, last, next, 0.009, 0.009, IRON)
		last = next
	_bake(works, at)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var core := SphereMesh.new()
	core.radius = 0.026
	core.height = 0.088
	core.radial_segments = 10
	core.rings = 6
	flame.mesh = core
	flame.position = Vector3(0, 0.10, 0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.material_override = glow(tone)
	root.add_child(flame)
	var lamp := Lamplight.hang(root, Vector3(0, 0.11, 0), power, 3.4 * size, 0.16 * size, tone)
	lamp.by_day = true
	return root

static func glow(tone: Color, strength := 1.0) -> StandardMaterial3D:
	var light := StandardMaterial3D.new()
	light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	light.albedo_color = Color(tone.lerp(Color.WHITE, 0.55) * strength, 1.0)
	return light

## What the lamplighter leans on, with a hook and a small flame at the top.
static func pole(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Pole"
	parent.add_child(root)
	var works := Node3D.new()
	root.add_child(works)
	WorldKit.piece(works, WorldKit.round_mesh(0.015, 0.011, 1.62, 8), Vector3(0, 0.0, 0), Color("#6d4f36", Surfaces.WOOD))
	WorldKit.piece(works, WorldKit.round_mesh(0.017, 0.017, 0.06, 8), Vector3(0, 0.79, 0), BRASS)
	var last := Vector3(0, 0.80, 0)
	for i in range(1, 6):
		var turn := PI * i / 5.0
		var next := Vector3(0, 0.80 + sin(turn) * 0.07, -0.05 + cos(turn) * 0.05)
		WorldKit.beam(works, last, next, 0.011, 0.011, BRASS)
		last = next
	_bake(works, Vector3(3.0, 1.0, 2.0))
	return root

## For a gardener, with something red in it.
static func basket(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	root.name = "Basket"
	parent.add_child(root)
	var works := Node3D.new()
	root.add_child(works)
	WorldKit.piece(works, WorldKit.round_mesh(0.095, 0.135, 0.13, 14), Vector3(0, -0.16, 0), REED)
	WorldKit.piece(works, WorldKit.round_mesh(0.14, 0.14, 0.02, 14), Vector3(0, -0.095, 0), REED.darkened(0.2))
	var last := Vector3(0, -0.10, 0.135)
	for i in range(1, 8):
		var turn := PI * i / 7.0
		var next := Vector3(0, -0.10 + sin(turn) * 0.16, cos(turn) * 0.135)
		WorldKit.beam(works, last, next, 0.016, 0.012, REED.darkened(0.12))
		last = next
	var blooms := [Color("#d5604f"), Color("#e7c35c"), Color("#c9546a"), Color("#e8e0cf"), Color("#d5604f"), Color("#8fae5d")]
	for i in blooms.size():
		var out := Vector3(0.06, 0, 0).rotated(Vector3.UP, i * TAU / 6.0) * (0.4 + 0.6 * (i % 2))
		WorldKit.piece(works, WorldKit.round_mesh(0.035, 0.016, 0.05, 8), Vector3(out.x, -0.075, out.z), Color(blooms[i], Surfaces.CLOTH))
	_bake(works, Vector3(1.0, 5.0, 2.0))
	return root

## Puts a thing into a hand. It goes wherever the arm goes.
static func give(who: RunnerAnimator, bone: int, thing: Node3D) -> BoneAttachment3D:
	var hand := BoneAttachment3D.new()
	hand.name = "Hand"
	who.skeleton.add_child(hand)
	hand.bone_idx = who.bone(bone)
	thing.reparent(hand, false)
	return hand

## One mesh out of all the pieces. Nothing that moves has grass around it.
static func _bake(works: Node3D, home: Vector3) -> void:
	var before := WorldKit.footprints.size()
	WorldKit.bake_blocks(works, Surfaces.loose(home), 1000.0)
	WorldKit.footprints.resize(before)
