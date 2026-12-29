class_name DriftMasonry
extends RefCounted
## What people once built in the lands that drift here now, as far as it still
## hangs together: loose stones, beams, decks, walls and the ring of an anchor.

const PALETTES := {
	"meadow": [Color("#c6c1b3", Surfaces.STONE), Color("#b4b0a5", Surfaces.STONE), Color("#d2ccbc", Surfaces.STONE), Color("#a9a69c", Surfaces.STONE)],
	"autumn": [Color("#cbb89c", Surfaces.STONE), Color("#b8a386", Surfaces.STONE), Color("#d8c8ab", Surfaces.STONE), Color("#a6947c", Surfaces.STONE)],
	"pines": [Color("#a7afb0", Surfaces.STONE), Color("#939c9f", Surfaces.STONE), Color("#b7bdb9", Surfaces.STONE), Color("#848e93", Surfaces.STONE)],
	"blossom": [Color("#d3c4c0", Surfaces.STONE), Color("#c0b0b0", Surfaces.STONE), Color("#dfd2c9", Surfaces.STONE), Color("#ad9fa4", Surfaces.STONE)],
	"dusk": [Color("#a5a2ba", Surfaces.STONE), Color("#918ea8", Surfaces.STONE), Color("#b5b1c4", Surfaces.STONE), Color("#7f7c98", Surfaces.STONE)]
}
const UNDERSIDE := Color("#837b8a", Surfaces.STONE)
const TIMBER := Color("#7d5f49", Surfaces.WOOD)
const DARK_TIMBER := Color("#5d4638", Surfaces.WOOD)
const CREAM := Color("#ead4a6", Surfaces.PAINT)
const RUST := Color("#b0704f", Surfaces.PAINT)
const LIVING := Color("#7fe0ff")
const EMBER := Color("#ff9d5c")
const RING := 2.35

static var _gems := {}
static var _glows := {}
var pale: Array = PALETTES.meadow
var _random := RandomNumberGenerator.new()

func _init(plan: MissionPlan) -> void:
	pale = PALETTES[plan.land]
	_random.seed = hash([plan.seed_value, plan.level, "stones"])

## One piece of a crossing. Whatever moves becomes a body of its own.
func lay(root: Node3D, piece: Dictionary) -> LooseStone:
	if piece.kind in ["drifter", "crumbler"]:
		return _loose(root, piece)
	var frame := Node3D.new()
	frame.position = piece.at
	frame.rotation.y = piece.yaw + piece.get("turn", 0.0)
	root.add_child(frame)
	match piece.kind:
		"stone": _stone(frame, piece.size, piece.has("mark"))
		"rest": _rest(frame, piece.size)
		"beam": _beam(frame, piece.size)
		"deck": _deck(frame, piece.size)
		"rail": WorldKit.vault_rail(frame, Vector3.UP * 0.57, piece.size.x - 0.2, RUST)
		"gate": _gate(frame, piece.size.x)
		"ledge": _ledge(frame, piece.size)
		"wall": _wall(frame, piece.size, piece.hand)
	return null

func _tone() -> Color:
	return pale[_random.randi() % pale.size()]

func _stone(frame: Node3D, size: Vector3, marked: bool) -> void:
	WorldKit.block(frame, Vector3.DOWN * size.y * 0.5, size, _tone(), 0.09, true)
	if marked:
		for side: float in [-1.0, 1.0]:
			var stripe := WorldKit.edge_mark(frame, Vector3(side * 0.42, 0.006, size.z * 0.18), 0.92, CREAM)
			stripe.rotation.y = side * 0.62
	else:
		WorldKit.moss(frame, Vector3(_random.randf_range(-0.2, 0.2) * size.x, 0.0, _random.randf_range(-0.2, 0.2) * size.z), Vector2(size.x, size.z) * _random.randf_range(0.45, 0.65))
	_hanging(frame, size)

## Rubble that never let go, and the light that holds it all up.
func _hanging(frame: Node3D, size: Vector3, glow := LIVING) -> void:
	for i in 3:
		var part := 1.0 - i * 0.22
		var rubble := WorldKit.block(frame, Vector3((i % 2 - 0.5) * size.x * 0.24, -size.y - 0.14 - i * 0.30, _random.randf_range(-0.16, 0.16) * size.z),
			Vector3(size.x * 0.56, 0.66, size.z * 0.52) * part, UNDERSIDE.lightened(0.05 * i), 0.10)
		rubble.rotation = Vector3(i * 0.3, i * 1.1, i * 0.22)
	_ember(frame, Vector3.DOWN * (size.y + 1.12), 0.19, glow)

func _rest(frame: Node3D, size: Vector3) -> void:
	WorldKit.block(frame, Vector3.DOWN * size.y * 0.5, size, pale[2], 0.10, true)
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.25, 0.25]:
			var tile := WorldKit.block(frame, Vector3(x * size.x * 0.88, -0.022, z * size.z * 0.88), Vector3(size.x * 0.40, 0.07, size.z * 0.40), _tone(), 0.03)
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (size.x * 0.5 - 0.22), 0.0, size.z * 0.5 - 0.24)
		WorldKit.block(frame, at + Vector3.UP * 0.18, Vector3(0.26, 0.38, 0.26), pale[3], 0.05, true)
		_ember(frame, at + Vector3.UP * 0.58, 0.09, EMBER)
	_hanging(frame, size)

func _beam(frame: Node3D, size: Vector3) -> void:
	WorldKit.block(frame, Vector3.DOWN * size.y * 0.5, size, TIMBER, 0.045, true)
	for end: float in [-1.0, 1.0]:
		WorldKit.block(frame, Vector3(0.0, -size.y * 0.52, end * (size.z * 0.5 - 0.34)), Vector3(size.x + 0.14, size.y + 0.05, 0.22), Color("#4f4a55", Surfaces.METAL), 0.03)
	var rock := WorldKit.block(frame, Vector3(0.0, -size.y - 0.36, 0.1), Vector3(size.x * 1.05, 0.80, size.z * 0.26), UNDERSIDE, 0.12)
	rock.rotation = Vector3(0.08, 0.2, 0.05)
	_ember(frame, Vector3(0.0, -size.y - 1.10, 0.1), 0.16)

func _deck(frame: Node3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	WorldKit.collider(frame, shape, Vector3.DOWN * size.y * 0.5)
	var boards := roundi(size.z / 0.42)
	for i in boards:
		var board := WorldKit.block(frame, Vector3(_random.randf_range(-0.05, 0.05), -0.05, ((i + 0.5) / boards - 0.5) * size.z),
			Vector3(size.x - _random.randf_range(0.0, 0.16), 0.10, size.z / boards - 0.02), TIMBER.lightened(_random.randf_range(-0.03, 0.08)), 0.02)
		board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for side: float in [-1.0, 1.0]:
		WorldKit.block(frame, Vector3(side * size.x * 0.34, -0.24, 0.0), Vector3(0.24, 0.28, size.z - 0.1), DARK_TIMBER, 0.04)
	for part: float in [-0.32, 0.32]:
		var rock := WorldKit.block(frame, Vector3(0.0, -0.74, part * size.z), Vector3(size.x * 0.72, 0.84, 1.5), UNDERSIDE, 0.14)
		rock.rotation = Vector3(0.1, part * 2.0, 0.07)
		_ember(frame, Vector3(0.0, -1.42, part * size.z), 0.18)

## A lintel to slide below. Its foot is as high as at Trail School.
func _gate(frame: Node3D, width: float) -> void:
	for side: float in [-1.0, 1.0]:
		WorldKit.block(frame, Vector3(side * (width * 0.5 - 0.02), 0.90, 0.0), Vector3(0.30, 1.84, 1.30), _tone(), 0.07, true)
		WorldKit.block(frame, Vector3(side * (width * 0.5 - 0.02), 1.94, 0.0), Vector3(0.44, 0.24, 1.44), pale[2], 0.05, true)
	WorldKit.block(frame, Vector3(0.0, 1.55, 0.0), Vector3(width, 0.62, 1.16), pale[0], 0.07, true)
	for side: float in [-1.0, 1.0]:
		var stripe := WorldKit.block(frame, Vector3(side * 0.40, 1.55, 0.590), Vector3(0.11, 0.40, 0.03), RUST, 0.012)
		stripe.rotation.z = side * 0.60
		stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ledge(frame: Node3D, size: Vector3) -> void:
	# One plain shape carries the runner, so nobody gets stuck below a rim.
	var shape := BoxShape3D.new()
	shape.size = size
	WorldKit.collider(frame, shape, Vector3.DOWN * size.y * 0.5)
	WorldKit.block(frame, Vector3.DOWN * 0.15, Vector3(size.x, 0.30, size.z), pale[2], 0.07)
	var rows := roundi((size.y - 0.3) / 0.68)
	for row in rows:
		var course := WorldKit.block(frame, Vector3.DOWN * (0.30 + (row + 0.5) * (size.y - 0.30) / rows), Vector3(size.x - 0.06, (size.y - 0.30) / rows - 0.01, size.z - 0.06), _tone(), 0.07)
		course.rotation.y = _random.randf_range(-0.012, 0.012)
	WorldKit.edge_mark(frame, Vector3(0.0, 0.004, size.z * 0.5 - 0.12), size.x * 0.72, CREAM)
	_hanging(frame, Vector3(size.x, size.y, size.z))

func _wall(frame: Node3D, size: Vector3, hand: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	WorldKit.collider(frame, shape, Vector3.DOWN * size.y * 0.5)
	var columns := 6
	for row in 5:
		for column in columns:
			var long := size.z / columns
			var tall := size.y / 5.0
			var stone := WorldKit.block(frame, Vector3(0.0, -(row + 0.5) * tall, ((column + 0.5) / columns - 0.5) * size.z + (0.0 if row % 2 == 0 else 0.10)),
				Vector3(size.x - _random.randf_range(0.0, 0.05), tall - 0.015, long - 0.015), _tone(), 0.045)
			stone.position.z = clampf(stone.position.z, -size.z * 0.5 + long * 0.5, size.z * 0.5 - long * 0.5)
	# Arrows along the way, on the side to run on.
	for i in 4:
		for side: float in [-1.0, 1.0]:
			var mark := WorldKit.block(frame, Vector3(-hand * (size.x * 0.5 + 0.008), -1.95 + side * 0.17, (1.5 - i) * size.z * 0.21), Vector3(0.03, 0.10, 0.56), RUST, 0.01)
			mark.rotation.x = side * 0.70
			mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: float in [-0.3, 0.0, 0.3]:
		var rock := WorldKit.block(frame, Vector3(0.0, -size.y - 0.30, part * size.z), Vector3(0.9, 0.9, 1.8), UNDERSIDE, 0.15)
		rock.rotation = Vector3(0.2, part * 3.0, 0.1)
		_ember(frame, Vector3(0.0, -size.y - 1.0, part * size.z), 0.17)

func _loose(root: Node3D, piece: Dictionary) -> LooseStone:
	var stone := LooseStone.new(piece)
	root.add_child(stone)
	var size: Vector3 = piece.size
	var skin := stone.skin
	if stone.swings():
		WorldKit.block(skin, Vector3.ZERO, size, pale[2], 0.10)
		var rim := WorldKit.block(skin, Vector3.UP * (size.y * 0.5 - 0.10), Vector3(size.x + 0.10, 0.12, size.z + 0.10), pale[3], 0.05)
		rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 2:
			var rock := WorldKit.block(skin, Vector3((i - 0.5) * 0.5, -size.y * 0.5 - 0.20 - i * 0.24, 0.0), Vector3(size.x * 0.62, 0.55, size.z * 0.60), UNDERSIDE, 0.10)
			rock.rotation = Vector3(0.1, i * 0.9, 0.14)
		for side: float in [-1.0, 1.0]:
			_ember(skin, Vector3(side * size.x * 0.34, -size.y * 0.5 - 0.62, 0.0), 0.20)
	else:
		# Broken into plates that barely hold on to each other.
		var red := Color("#b58a6f", Surfaces.STONE)
		for i in 4:
			var half := Vector2(size.x, size.z) * 0.5
			var plate := WorldKit.block(skin, Vector3((i % 2 - 0.5) * half.x, _random.randf_range(-0.03, 0.0), (i / 2 - 0.5) * half.y),
				Vector3(half.x - 0.05, size.y, half.y - 0.05), red.lightened(_random.randf_range(-0.04, 0.10)), 0.05)
			plate.rotation = Vector3(_random.randf_range(-0.03, 0.03), _random.randf_range(-0.05, 0.05), _random.randf_range(-0.03, 0.03))
		_ember(skin, Vector3.DOWN * (size.y * 0.5 + 0.30), 0.13, EMBER)
	WorldKit.bake_blocks(skin, Surfaces.loose(stone.home), 40.0)
	return stone

## Something of what stood here, on land that nobody lives on any more.
func ruin(root: Node3D, foot: Vector3, yaw: float) -> void:
	var frame := Node3D.new()
	frame.position = foot
	frame.rotation.y = yaw
	root.add_child(frame)
	match _random.randi() % 3:
		0:
			# A broken column with its top beside it.
			WorldKit.block(frame, Vector3.UP * 0.12, Vector3(1.05, 0.42, 1.05), pale[3], 0.07, true)
			var courses := 2 + _random.randi() % 3
			for i in courses:
				var drum := WorldKit.block(frame, Vector3(_random.randf_range(-0.03, 0.03), 0.64 + i * 0.63, 0.0), Vector3(0.72, 0.62, 0.72), _tone(), 0.07, true)
				drum.rotation.y = _random.randf_range(-0.06, 0.06)
			WorldKit.block(frame, Vector3(1.0, 0.20, 0.5), Vector3(0.74, 0.62, 0.72), _tone(), 0.07, true).rotation = Vector3(0.24, 0.7, 0.16)
		1:
			# The corner of a house.
			for row in 3:
				for column in 3 - row:
					WorldKit.block(frame, Vector3(column * 0.86, 0.24 + row * 0.52, 0.0), Vector3(0.84, 0.51, 0.50), _tone(), 0.06, true)
					if row < 2:
						WorldKit.block(frame, Vector3(-0.18, 0.24 + row * 0.52, 0.68 + column * 0.86), Vector3(0.50, 0.51, 0.84), _tone(), 0.06, true)
		_:
			# Half an arch.
			WorldKit.block(frame, Vector3.UP * 0.12, Vector3(1.0, 0.42, 1.0), pale[3], 0.07, true)
			for i in 4:
				WorldKit.block(frame, Vector3(0.0, 0.64 + i * 0.63, 0.0), Vector3(0.70, 0.62, 0.70), _tone(), 0.07, true)
			for i in 3:
				var turn := i * 0.32
				var stone := WorldKit.block(frame, Vector3(1.4 - cos(turn) * 1.4, 3.15 + sin(turn) * 1.4, 0.0), Vector3(0.72, 0.48, 0.70), _tone(), 0.06, true)
				stone.rotation.z = -turn

## What a dark crystal grows on when it does not grow from the ground.
func perch(root: Node3D, foot: Vector3, height: float, yaw: float) -> void:
	var frame := Node3D.new()
	frame.position = foot
	frame.rotation.y = yaw
	root.add_child(frame)
	WorldKit.block(frame, Vector3.UP * (height * 0.5 - 0.25), Vector3(1.9, height + 0.5, 1.9), pale[1], 0.09, true)
	WorldKit.edge_mark(frame, Vector3(0.0, height + 0.004, 0.84), 1.4, CREAM)
	if height > 2.05:
		# Too high to climb at once.
		WorldKit.block(frame, Vector3(0.0, 0.45, 1.65), Vector3(1.5, 1.5, 1.4), pale[3], 0.09, true)

## Small rocks far beside the way, so that empty air is not empty.
func debris(root: Node3D, at: Vector3, size: float) -> void:
	for i in 3:
		var rock := WorldKit.block(root, at + Vector3(_random.randf_range(-0.4, 0.4), -0.35 * i, _random.randf_range(-0.4, 0.4)) * size,
			Vector3(_random.randf_range(0.8, 1.3), 0.7, _random.randf_range(0.7, 1.2)) * size * (1.0 - i * 0.22), UNDERSIDE.lightened(0.10 - i * 0.05), 0.12 * size)
		rock.rotation = Vector3(_random.randf() * 0.5, _random.randf() * TAU, _random.randf() * 0.5)

func ring(root: Node3D) -> void:
	var middle := Vector3(0.0, RING - 0.10, 0.0)
	for i in 18:
		var turn := (i + 0.5) * TAU / 18.0
		var stone := WorldKit.block(root, middle + Vector3(cos(turn), sin(turn), 0.0) * (RING + 0.18), Vector3(0.66, 0.80, 0.80 + 0.10 * (i % 2)), _tone(), 0.07, true)
		stone.rotation.z = turn
	for step in 2:
		WorldKit.block(root, Vector3(0.0, -0.07 - step * 0.06, 0.10), Vector3(4.6 + step * 1.1, 0.26, 3.0 + step * 1.1), pale[3 - step], 0.06, true)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(root, Vector3(side * 3.35, 0.62, 0.9), Vector3(0.62, 1.40, 0.62), pale[1], 0.07, true)
		WorldKit.block(root, Vector3(side * 3.35, 1.38, 0.9), Vector3(0.80, 0.18, 0.80), pale[2], 0.05, true)

func _ember(parent: Node3D, at: Vector3, size: float, tone := LIVING) -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = gem(Vector3(size, size * 1.9, size))
	if not _glows.has(tone):
		var finish := StandardMaterial3D.new()
		finish.albedo_color = tone
		finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glows[tone] = finish
	glow.material_override = _glows[tone]
	glow.position = at
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.visibility_range_end = 140.0
	parent.add_child(glow)

static func gem(size: Vector3) -> ArrayMesh:
	if not _gems.has(size):
		_gems[size] = OldRoute._gem(size)
	return _gems[size]
