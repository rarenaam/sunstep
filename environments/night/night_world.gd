class_name NightWorld
extends Node3D
## The last evening of the north quarter, built from the plan in NightLayout: a
## square full of people, a road, a bridge, an orchard and a hill with a gate on
## it. A line of light cuts it loose, and slab after slab goes down behind it.
## This only shows it. Where the line is and who runs is up to NightRun.

signal finished

## Milliseconds of work in one frame.
const BUDGET := 5.0
const EARTH := Color("#5f4738", Surfaces.STONE)
const ROCK := [Color("#6d625f", Surfaces.STONE), Color("#5f5a66", Surfaces.STONE), Color("#746a62", Surfaces.STONE)]
const PAVING := [Color("#9a9184", Surfaces.STONE), Color("#a79d8d", Surfaces.STONE), Color("#8d867e", Surfaces.STONE), Color("#b0a593", Surfaces.STONE)]
const PALE := [Color("#a5a196", Surfaces.STONE), Color("#96938a", Surfaces.STONE), Color("#b0ab9e", Surfaces.STONE)]
const TURF := Color("#5f7a45", Surfaces.MOSS)
const HAY := [Color("#c7a052", Surfaces.CLOTH), Color("#b8924a", Surfaces.CLOTH), Color("#d1ad63", Surfaces.CLOTH)]
const HOUSES := [[Color("#d9b48a", Surfaces.PLASTER), Color("#8c5a45", Surfaces.TILE)], [Color("#9fb0b8", Surfaces.PLASTER), Color("#4f6b72", Surfaces.TILE)],
	[Color("#d8c08e", Surfaces.PLASTER), Color("#77594a", Surfaces.TILE)], [Color("#b7a79a", Surfaces.PLASTER), Color("#5a5f66", Surfaces.TILE)],
	[Color("#cfa37c", Surfaces.PLASTER), Color("#6a7a58", Surfaces.TILE)], [Color("#b9b7a0", Surfaces.PLASTER), Color("#8a5f5a", Surfaces.TILE)]]
const CROWNS := ["oak", "willow", "oak", "gold"]
const BLOSSOM := ["blossom", "blossom", "gold"]
## Everybody who stood on the square. Owen does not remember their faces.
const CROWD := [["nell", "guide", Vector2(-3.6, -4.6), 1.0], ["ada", "guide", Vector2(-5.0, -5.4), 0.98], ["tobias", "keeper", Vector2(3.4, -8.2), 1.0], ["jory", "keeper", Vector2(4.5, -7.6), 0.7],
	["", "trainer", Vector2(5.6, -13.4), 1.0], ["nell", "guide", Vector2(-4.4, -16.8), 0.94], ["pim", "guide", Vector2(-3.5, -17.5), 0.64], ["", "keeper", Vector2(3.6, -21.6), 1.0], ["ada", "guide", Vector2(-2.6, -36.2), 1.0], ["tobias", "keeper", Vector2(3.0, -53.0), 1.0]]
const TINT := Color("#79c6ff")
const RADIUS := 2.02
const HOLLOW := 11

## Everything that belongs to one slab.
class Piece:
	var slab: NightLayout.Slab
	var root: Node3D
	var home := Vector3.ZERO
	var bodies: Array[StaticBody3D] = []
	## Seconds on the way down, or less than 0 while it holds.
	var falling := -1.0
	## A little sooner or later than its neighbors.
	var delay := 0.0
	var turn := Vector3.ZERO
	var gone := false

var done := false
## Everything hangs in the air: this is where the memory ends.
var frozen := false
## How far the light is, as a place in NightLayout, and whether it shows.
var line := NightLayout.LINE_START
var lit := 0.0
var pieces: Array[Piece] = []
var figure: RunnerAnimator
var _half_mark := ShaderMaterial.new()
var gate_light := ShaderMaterial.new()
var _plants: ValleyVegetation
var _hurry := false
var _since := 0
var _works: Node3D
var _curtain := MeshInstance3D.new()
var _curtain_light := ShaderMaterial.new()
var _sweep: Array[Lamplight] = []
var _creatures: Array[HollowCreature] = []
var _places := PackedVector3Array()
var _people: Array[RunnerAnimator] = []
var _faces: Array[ShaderMaterial] = []
var _spots := PackedVector2Array()
var _stars: Array[Node3D] = []
var _clock := 0.0
var _tick := 0.0
## Seconds since all of it broke at once, or less than 0.
var _shattered := -1.0
var _shake := AudioStreamPlayer3D.new()
var _rumble := 0.0
var _random := RandomNumberGenerator.new()
var _finishes: Array[ShaderMaterial] = []

func _init() -> void:
	name = "Night"
	process_mode = Node.PROCESS_MODE_ALWAYS

## Takes a second or two, spread over many frames, unless somebody is waiting.
func build(plants: ValleyVegetation, hurry := false) -> void:
	position = Vector3(NightLayout.CENTER.x, NightLayout.LIFT, NightLayout.CENTER.y)
	_plants = plants
	_hurry = hurry
	_random.seed = 1207
	_since = Time.get_ticks_usec()
	for i in 5:
		_finishes.append(Surfaces.loose(Vector3(i * 7.3, i * 2.1, i * 5.7)))
	var before := WorldKit.footprints.size()
	var builder := VillageBuildings.new()
	for slab in NightLayout.slabs():
		_lay(slab, builder)
		WorldKit.footprints.resize(before)
		await _breathe()
	builder.free()
	_works = Node3D.new()
	_works.name = "Gate"
	add_child(_works)
	_works.position = Vector3(NightLayout.GATE.x, NightLayout.TERRACE, NightLayout.GATE.y)
	_raise_gate()
	WorldKit.footprints.resize(before)
	await _breathe()
	_gather_people()
	await _breathe()
	_draw_line()
	_call_the_hollow()
	await _breathe()
	_hang_stars()
	_shake.stream = preload("res://assets/audio/hollow_fall.wav")
	_shake.bus = &"Effects"
	_shake.unit_size = 14.0
	_shake.max_distance = 90.0
	add_child(_shake)
	done = true
	finished.emit()

## Finishes what is left within this frame.
func hurry() -> void:
	_hurry = true

func _breathe() -> void:
	if _hurry or Time.get_ticks_usec() - _since < BUDGET * 1000.0:
		return
	await get_tree().process_frame
	_since = Time.get_ticks_usec()

# --- The ground ---

func _lay(slab: NightLayout.Slab, builder: VillageBuildings) -> void:
	var piece := Piece.new()
	piece.slab = slab
	piece.home = Vector3(slab.middle.x, slab.top, slab.middle.y)
	piece.root = Node3D.new()
	piece.root.name = "Slab_%d" % pieces.size()
	add_child(piece.root)
	piece.root.position = piece.home
	piece.delay = _random.randf_range(0.0, 0.3)
	piece.turn = Vector3(_random.randf_range(-0.28, 0.28), _random.randf_range(-0.10, 0.10), _random.randf_range(-0.28, 0.28))
	var wide := slab.size.x
	var long := slab.size.y
	var works := Node3D.new()
	piece.root.add_child(works)
	var body := BoxShape3D.new()
	body.size = Vector3(wide, 1.3, long)
	WorldKit.collider(piece.root, body, Vector3(0.0, -0.65, 0.0))
	match slab.kind:
		"turf", "field":
			WorldKit.block(works, Vector3(0, -0.20, 0), Vector3(wide, 0.40, long), TURF.lerp(Color("#6d8449", Surfaces.MOSS), _random.randf()), 0.07)
		"terrace", "bridge":
			_pave(works, wide, long, PALE, 1.5, 0.34)
		"steps":
			_pave(works, wide, long, PAVING, 1.1, 0.30)
			WorldKit.block(works, Vector3(0, -0.05, long * 0.5 - 0.10), Vector3(wide - 0.05, 0.16, 0.24), PALE[2], 0.03)
		_:
			_pave(works, wide, long, PAVING, 0.95, 0.30)
	_underside(works, wide, long, slab.kind)
	if slab.kind == "bridge":
		for side: int in [-1, 1]:
			for i in 3:
				WorldKit.block(works, Vector3(side * (wide * 0.5 - 0.16), 0.22, (i - 1) * long * 0.32), Vector3(0.30, 0.44, long * 0.30), PALE[i], 0.05, true)
	var green := {}
	if slab.kind in ["turf", "field"]:
		_sow(slab, green, 1.5 if slab.kind == "turf" else 0.35)
	for thing: Array in slab.things:
		_furnish(piece, works, thing, builder, green)
	WorldKit.bake_blocks(piece.root, _finishes[pieces.size() % _finishes.size()], 1000.0)
	if not green.is_empty():
		_plants.show_on(piece.root, "Plants", green)
	for part in piece.root.find_children("*", "StaticBody3D", true, false):
		piece.bodies.append(part as StaticBody3D)
	pieces.append(piece)

func _pave(works: Node3D, wide: float, long: float, tones: Array, stone: float, thick: float) -> void:
	WorldKit.block(works, Vector3(0, -thick * 0.5 - 0.06, 0), Vector3(wide, thick, long), tones[2].darkened(0.28), 0.05)
	var columns := maxi(2, roundi(wide / (stone * 1.35)))
	var rows := maxi(2, roundi(long / stone))
	var step := Vector2(wide / columns, long / rows)
	for row in rows:
		var shift := (row % 2) * 0.5 - 0.25
		for column in columns + 1:
			var from := clampf((column - 0.5 + shift) * step.x, 0.0, wide)
			var to := clampf((column + 0.5 + shift) * step.x, 0.0, wide)
			if to - from < 0.12:
				continue
			var tone: Color = tones[_random.randi() % tones.size()]
			WorldKit.block(works, Vector3((from + to) * 0.5 - wide * 0.5, -0.06 + _random.randf_range(-0.008, 0.0), (row + 0.5) * step.y - long * 0.5),
				Vector3(to - from - 0.035, 0.12, step.y - 0.035), tone.darkened(_random.randf() * 0.10), 0.035)

## What nobody ever saw, until it broke off.
func _underside(works: Node3D, wide: float, long: float, kind: String) -> void:
	WorldKit.block(works, Vector3(0, -0.80, 0), Vector3(wide * 0.985, 0.95, long * 0.985), EARTH if kind != "bridge" else PALE[1].darkened(0.2), 0.10)
	var deep := 2 if kind != "bridge" else 3
	for i in deep:
		var share := 0.84 - i * 0.24
		var chunk := WorldKit.block(works, Vector3(_random.randf_range(-0.3, 0.3), -1.75 - i * 1.05, _random.randf_range(-0.3, 0.3)),
			Vector3(wide * share, 1.3, long * share), ROCK[_random.randi() % ROCK.size()], 0.22)
		chunk.rotation = Vector3(_random.randf_range(-0.05, 0.05), _random.randf_range(-0.12, 0.12), _random.randf_range(-0.05, 0.05))

func _sow(slab: NightLayout.Slab, green: Dictionary, much: float) -> void:
	for i in roundi(slab.size.x * slab.size.y * much):
		var at := Vector2(_random.randf_range(-0.47, 0.47) * slab.size.x, _random.randf_range(-0.47, 0.47) * slab.size.y)
		_plant(green, "grass" if i % 9 != 0 else "flowers", at, _random.randf_range(0.7, 1.15))

func _plant(green: Dictionary, model: String, at: Vector2, size: float) -> void:
	if not green.has(model):
		green[model] = []
	green[model].append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled_local(Vector3(size, size * _random.randf_range(0.92, 1.1), size)), Vector3(at.x, -0.015, at.y)))

func _furnish(piece: Piece, works: Node3D, thing: Array, builder: VillageBuildings, green: Dictionary) -> void:
	var at := Vector3(thing[1], 0.0, thing[2]) if thing[1] is float else Vector3.ZERO
	match thing[0]:
		"house":
			var number: int = thing[2]
			builder._cottage(Vector2.ZERO, thing[1], HOUSES[number][0], HOUSES[number][1], 0.0)
			var house := builder.get_child(builder.get_child_count() - 1) as Node3D
			builder.remove_child(house)
			piece.root.add_child(house)
			# The door is on the side of the road.
			var side := signf(piece.slab.middle.x)
			house.position = Vector3(side * 1.1, 0.0, 0.0)
			house.rotation.y = -side * PI * 0.5
		"lamp":
			var post := Node3D.new()
			piece.root.add_child(post)
			post.position = at
			WorldKit.block(post, Vector3.UP * 0.15, Vector3(0.34, 0.32, 0.34), VillageBuildings.STONE, 0.07)
			WorldKit.block(post, Vector3.UP * 1.04, Vector3(0.11, 1.93, 0.11), VillageBuildings.TIMBER, 0.02)
			WorldKit.block(post, Vector3.UP * 2.08, Vector3(0.235, 0.31, 0.235), VillageBuildings.FLAME, 0.018)
			WorldKit.block(post, Vector3.UP * 2.28, Vector3(0.31, 0.10, 0.31), VillageBuildings.IRON, 0.03)
			WorldKit.block(post, Vector3.UP * 1.88, Vector3(0.31, 0.10, 0.31), VillageBuildings.IRON, 0.03)
			Lamplight.hang(post, Vector3.UP * 2.08, 2.8, 9.0)
		"bench":
			WorldKit.block(works, at + Vector3(0, 0.42, 0), Vector3(1.5, 0.08, 0.42), VillageBuildings.BENCH, 0.02, true)
			for side: int in [-1, 1]:
				WorldKit.block(works, at + Vector3(side * 0.56, 0.20, 0), Vector3(0.12, 0.42, 0.38), VillageBuildings.TIMBER, 0.02)
		"well":
			for i in 12:
				var turn := i * TAU / 12.0
				WorldKit.block(works, at + Vector3(cos(turn) * 1.05, 0.34, sin(turn) * 1.05), Vector3(0.34, 0.70, 0.56), PAVING[i % 4], 0.07).rotation.y = -turn
			var rim := CylinderShape3D.new()
			rim.radius = 1.24
			rim.height = 0.70
			WorldKit.collider(piece.root, rim, at + Vector3.UP * 0.35)
			for side: int in [-1, 1]:
				WorldKit.block(works, at + Vector3(side * 1.02, 1.25, 0), Vector3(0.14, 1.9, 0.14), VillageBuildings.TIMBER, 0.02)
			for side: int in [-1, 1]:
				WorldKit.block(works, at + Vector3(0, 2.30, side * 0.42), Vector3(2.5, 0.08, 0.98), VillageBuildings.AUBURN, 0.03).rotation.x = side * 0.62
		"tree":
			var orchard := piece.slab.middle.y < -100.0
			var size: float = thing[3]
			var crown: String = (BLOSSOM if orchard else CROWNS)[_random.randi() % 3]
			_plant(green, "trunk", Vector2(at.x, at.z), size)
			green[crown] = green.get(crown, []) + [green["trunk"][-1]]
			var trunk := CylinderShape3D.new()
			trunk.radius = size * 0.28
			trunk.height = size * 2.42
			WorldKit.collider(piece.root, trunk, at + Vector3.UP * trunk.height * 0.48)
		"bales":
			# Somebody was going home with a full cart.
			for i in 8:
				var bale := WorldKit.block(works, at + Vector3((i - 3.5) * 1.06, 0.36, 0.0), Vector3(1.02, 0.72, 0.80), HAY[i % 3], 0.10)
				bale.rotation.y = _random.randf_range(-0.05, 0.05)
			WorldKit.edge_mark(works, at + Vector3(0, 0.73, 0), 5.0, Color("#ead4a6"))
			var row := BoxShape3D.new()
			row.size = Vector3(8.5, 0.74, 0.80)
			WorldKit.collider(piece.root, row, at + Vector3.UP * 0.37)
			for i in 3:
				WorldKit.block(works, at + Vector3(-3.2 + i * 1.1, 0.30, 1.5 + 0.3 * (i % 2)), Vector3(0.9, 0.60, 0.7), HAY[(i + 1) % 3], 0.10, true).rotation.y = 0.5 * i
		"beam":
			# The front of a barn came down. There is just enough room below it.
			for side: int in [-1, 1]:
				WorldKit.block(works, at + Vector3(side * 4.05, 0.52, 0.0), Vector3(0.46, 1.06, 1.5), VillageBuildings.STONE, 0.08, true)
			for i in 4:
				var plank := WorldKit.block(works, at + Vector3(0.0, 1.18 + (i % 2) * 0.05, -0.57 + i * 0.38), Vector3(8.7, 0.30, 0.34), VillageBuildings.TIMBER.lightened(0.05 * (i % 2)), 0.04)
				plank.rotation.y = _random.randf_range(-0.02, 0.02)
			for i in 5:
				WorldKit.block(works, at + Vector3((i - 2) * 1.8, 1.95, -0.1), Vector3(0.18, 1.35, 0.16), VillageBuildings.TIMBER, 0.02).rotation.z = 0.16 * (i % 3 - 1)
			WorldKit.block(works, at + Vector3(0.0, 2.62, -0.1), Vector3(8.4, 0.20, 0.24), VillageBuildings.TIMBER, 0.03).rotation.z = 0.03
			WorldKit.edge_mark(works, at + Vector3(0, 1.19, 0.79), 5.0, Color("#ead4a6")).rotation.x = PI * 0.5
			var roof := BoxShape3D.new()
			roof.size = Vector3(8.7, 1.70, 1.5)
			WorldKit.collider(piece.root, roof, at + Vector3.UP * 1.88)
		"trunk":
			var log := WorldKit.piece(works, WorldKit.round_mesh(0.36, 0.36, piece.slab.size.x - 0.05, 12), at + Vector3.UP * 0.36, Color("#6a5240", Surfaces.BARK))
			log.rotation.z = PI * 0.5
			var shape := BoxShape3D.new()
			shape.size = Vector3(piece.slab.size.x, 0.72, 0.62)
			WorldKit.collider(piece.root, shape, at + Vector3.UP * 0.36)
		"fence":
			for i in 3:
				WorldKit.vault_rail(works, at + Vector3((i - 1) * 2.25, 0.58, 0.0), 2.2, Color("#8f6f4d", Surfaces.WOOD))

# --- The gate ---

func _raise_gate() -> void:
	var middle := Vector3(0.0, RADIUS - 0.10, 0.0)
	for i in 18:
		var turn := (i + 0.5) * TAU / 18
		var out := Vector3(cos(turn), sin(turn), 0.0)
		WorldKit.block(_works, middle + out * (RADIUS + 0.16), Vector3(0.60, 0.70, 0.74 + 0.10 * (i % 2)), PALE[i % 3], 0.07, true).rotation.z = turn
	for step in 2:
		WorldKit.block(_works, Vector3(0.0, 0.02 - step * 0.10, 0.10 + step * 0.42), Vector3(3.0 + step * 0.8, 0.24, 1.5 + step * 0.4), PALE[2 - step], 0.06, true)
	for side: int in [-1, 1]:
		WorldKit.block(_works, Vector3(side * 4.6, 1.5, 0.4), Vector3(0.7, 3.0, 0.7), PALE[1], 0.08, true)
		WorldKit.block(_works, Vector3(side * 4.6, 3.12, 0.4), Vector3(0.95, 0.24, 0.95), PALE[2], 0.06)
	WorldKit.bake_blocks(_works, Surfaces.loose(Vector3(3, 1, 4)), 1000.0)
	# All four stones are still there tonight.
	var shine := StandardMaterial3D.new()
	shine.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shine.albedo_color = OldRoute.LIVING
	for side in 4:
		var gem := MeshInstance3D.new()
		gem.mesh = OldRoute._gem(Vector3(0.17, 0.44, 0.17))
		gem.material_override = shine
		gem.position = middle + Vector3(cos(side * PI * 0.5), sin(side * PI * 0.5), 0.0) * (RADIUS + (0.72 if side != 3 else -0.42))
		gem.rotation.z = side * PI * 0.5 - PI * 0.5
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_works.add_child(gem)
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * RADIUS * 2.02
	gate_light.shader = preload("res://shaders/null_gate.gdshader")
	sheet.material = gate_light
	var opening := MeshInstance3D.new()
	opening.name = "Null"
	opening.mesh = sheet
	opening.position = middle
	opening.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_works.add_child(opening)
	Lamplight.hang(_works, middle + Vector3(0, 0, 1.4), 2.6, 11.0, 0.0, Color("#8f7bff")).by_day = true
	# Somebody holds it open.
	figure = RunnerAnimator.new()
	figure.name = "Seventh"
	figure.outfit = preload("res://assets/characters/guide.glb")
	figure.look = preload("res://assets/characters/folk/faceless.res")
	figure.scale = Vector3.ONE * 1.42
	figure.position = Vector3(1.02, 0.02, 1.06)
	figure.rotation.y = 0.28
	_works.add_child(figure)
	figure.offering = 1.0
	for i in 30:
		figure.animate(RunnerAnimator.Clip.IDLE, 0.0, 0.0, 0.0, 0.05)
	var half := MeshInstance3D.new()
	half.name = "Half a mark"
	var plate := QuadMesh.new()
	plate.size = Vector2(0.50, 0.50)
	_half_mark.shader = preload("res://shaders/mark_half.gdshader")
	AstralPath.paint(_half_mark, 6)
	plate.material = _half_mark
	half.mesh = plate
	half.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	half.position = Vector3(0.0, 1.31, 0.335)
	half.rotation.x = -0.20
	figure.add_child(half)
	# Below the hood there is nothing at all, not even a shadow.
	var nobody := MeshInstance3D.new()
	nobody.name = "Nobody"
	var round_shape := SphereMesh.new()
	round_shape.radius = 0.5
	round_shape.height = 1.0
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("#030208")
	round_shape.material = dark
	nobody.mesh = round_shape
	nobody.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	figure.add_child(nobody)
	HeldThings.give(figure, 3, nobody)
	var neck := figure.skeleton.get_bone_global_rest(figure.bone(3))
	nobody.transform = neck.affine_inverse() * Transform3D(Basis.from_scale(Vector3(0.37, 0.42, 0.36)), Vector3(0.0, 1.572, 0.0))

## From 0, with their back to us, to 1, looking at whoever called.
func turn_figure(share: float) -> void:
	var rig := figure.skeleton
	var easy := smoothstep(0.0, 1.0, share)
	_half_mark.set_shader_parameter("seen", 1.0 - smoothstep(0.35, 0.8, easy))
	for part: Array in [[1, 0.35], [2, 0.55], [3, 1.45]]:
		var index := figure.bone(part[0])
		var rest := rig.get_bone_rest(index).basis.get_rotation_quaternion()
		rig.set_bone_pose_rotation(index, rest * Quaternion(Vector3.UP, part[1] * easy))

func gate_middle() -> Vector3:
	return _works.global_position + Vector3.UP * (RADIUS - 0.10)

# --- The people ---

func _gather_people() -> void:
	for i in CROWD.size():
		var who: Array = CROWD[i]
		var body := RunnerAnimator.new()
		body.outfit = load("res://assets/characters/%s.glb" % who[1])
		if who[0] != "":
			body.look = load("res://assets/characters/folk/%s.res" % who[0])
		body.idle_offset = i * 1.7
		var spot: Vector2 = who[2]
		body.position = Vector3(spot.x, NightLayout.ground(spot), spot.y)
		# Everybody looks at the light in the north.
		body.rotation.y = _random.randf_range(-0.35, 0.35)
		body.scale = Vector3.ONE * who[3]
		add_child(body)
		var ghost := ShaderMaterial.new()
		ghost.shader = preload("res://shaders/ghost.gdshader")
		ghost.set_shader_parameter("tone", TINT)
		for part in body.find_children("*", "MeshInstance3D", true, false):
			(part as MeshInstance3D).material_override = ghost
			(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if who[3] < 0.8:
			body.skeleton.set_bone_pose_scale(body.bone(3), Vector3.ONE * 1.22)
		_people.append(body)
		_faces.append(ghost)
		_spots.append(spot)

# --- The light and what comes after it ---

func _draw_line() -> void:
	var sheet := QuadMesh.new()
	sheet.size = Vector2(96.0, 15.0)
	_curtain_light.shader = preload("res://shaders/cut_line.gdshader")
	sheet.material = _curtain_light
	_curtain.name = "The line"
	_curtain.mesh = sheet
	_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_curtain.extra_cull_margin = 4.0
	add_child(_curtain)
	for i in 3:
		var lamp := Lamplight.hang(self, Vector3((i - 1) * 7.0, 1.2, 0.0), 3.4, 10.0, 0.0, TINT)
		lamp.by_day = true
		_sweep.append(lamp)

func _call_the_hollow() -> void:
	for i in HOLLOW:
		var kind := HollowCreature.Kind.HERALD if i == 5 else (HollowCreature.Kind.GAZER if i % 3 != 0 else HollowCreature.Kind.LEECH)
		var one := HollowCreature.make(kind)
		add_child(one)
		one.mood = HollowCreature.Mood.COMING
		one.hide()
		_creatures.append(one)
		_places.append(Vector3((i - 5) * 2.7 + _random.randf_range(-0.9, 0.9), _random.randf_range(0.4, 4.2), _random.randf_range(7.0, 19.0)))

## Seven lights, far away in the north.
func _hang_stars() -> void:
	for i in 7:
		var star := Node3D.new()
		star.name = "Light_%d" % (i + 1)
		add_child(star)
		var core := MeshInstance3D.new()
		var ball := SphereMesh.new()
		ball.radius = 0.55
		ball.height = 1.1
		ball.radial_segments = 12
		ball.rings = 6
		core.mesh = ball
		core.material_override = HeldThings.glow(TINT)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.add_child(core)
		var tail := MeshInstance3D.new()
		var streak := QuadMesh.new()
		streak.size = Vector2(1.5, 22.0)
		streak.center_offset = Vector3(0, 11.0, 0)
		streak.material = ShaderMaterial.new()
		(streak.material as ShaderMaterial).shader = preload("res://shaders/falling_light.gdshader")
		tail.mesh = streak
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.add_child(tail)
		star.hide()
		_stars.append(star)

## The seven come down. `share` runs from 0 to 1.
func drop_lights(share: float) -> void:
	for i in _stars.size():
		var part := clampf(share * 1.7 - i * 0.10, 0.0, 1.0)
		var star := _stars[i]
		star.visible = part > 0.0 and part < 1.0
		star.position = Vector3((i - 3) * 9.0, lerpf(118.0, 13.0, part * part * 0.4 + part * 0.6), NightLayout.GATE.y - 14.0 - absf(i - 3.0) * 2.0)

# --- What happens ---

## Everything stands where it stood, from this place on.
func restore(from: float) -> void:
	line = from
	_shattered = -1.0
	for piece in pieces:
		if piece.slab.middle.y > from:
			piece.falling = 0.0
			piece.gone = true
			piece.root.hide()
			_carry(piece, false)
			continue
		piece.falling = -1.0
		piece.gone = false
		piece.root.show()
		piece.root.transform = Transform3D(Basis.IDENTITY, piece.home)
		_carry(piece, true)
	for i in _faces.size():
		_faces[i].set_shader_parameter("presence", 1.0 if _spots[i].y < from else 0.0)

func _carry(piece: Piece, on: bool) -> void:
	for body in piece.bodies:
		body.collision_layer = 1 if on else 0

func _process(delta: float) -> void:
	if not done or not is_visible_in_tree():
		return
	delta = minf(delta, 0.1)
	var paused := get_tree().paused
	if not frozen and not paused:
		_clock += delta
	_curtain.visible = lit > 0.0
	_curtain.position = Vector3(0.0, 7.45 + NightLayout.ground(Vector2(0.0, line)), line)
	_curtain_light.set_shader_parameter("power", lit)
	for lamp in _sweep:
		lamp.position.z = line - 0.6
		lamp.position.y = NightLayout.ground(Vector2(0.0, line)) + 1.4
		lamp.strength = 3.4 * lit
		lamp.burn(1.0)
		lamp.visible = lit > 0.02
	if frozen or paused:
		return
	_let_go(delta)
	_follow_the_line(delta)
	_tick += delta
	if _tick >= 0.05:
		for i in _people.size():
			var left := smoothstep(1.5, 9.0, line - _spots[i].y)
			_faces[i].set_shader_parameter("presence", left)
			_people[i].visible = left > 0.0
			if left > 0.0:
				_people[i].animate(RunnerAnimator.Clip.IDLE, 0.0, 0.0, 0.0, _tick)
		_tick = 0.0

func _let_go(delta: float) -> void:
	var broke := false
	if _shattered >= 0.0:
		_shattered += delta
	for piece in pieces:
		if piece.gone:
			continue
		var slab := piece.slab
		if piece.falling < 0.0:
			if _shattered < 0.0 and (lit <= 0.0 or line > slab.south() + 1.5):
				if piece.root.position != piece.home:
					piece.root.transform = Transform3D(Basis.IDENTITY, piece.home)
				continue
			# It knows before we do.
			var worry := smoothstep(slab.south() + 1.5, slab.middle.y, line) if _shattered < 0.0 else 1.0
			piece.root.position = piece.home + Vector3(sin(_clock * 47.0 + slab.middle.x), sin(_clock * 61.0) * 0.6, cos(_clock * 53.0)) * 0.022 * worry
			if line < slab.middle.y - piece.delay * 4.0 or _shattered > 0.25 + piece.delay * 3.0:
				piece.falling = 0.0
				broke = true
			continue
		piece.falling += delta
		var time := piece.falling
		piece.root.position = piece.home + Vector3.DOWN * (1.2 * time + 5.6 * time * time)
		piece.root.basis = Basis.from_euler(piece.turn * minf(time, 3.0) * 0.8)
		if time > 0.22 and piece.bodies.size() > 0 and piece.bodies[0].collision_layer != 0:
			_carry(piece, false)
		if time > 3.6:
			piece.gone = true
			piece.root.hide()
	if broke:
		_rumble -= 1.0
		if _rumble <= 0.0:
			_rumble = 2.0
			_shake.position = Vector3(0.0, NightLayout.ground(Vector2(0.0, line)), line)
			_shake.pitch_scale = _random.randf_range(0.45, 0.62)
			_shake.volume_db = -4.0
			_shake.play()

## First the light, then the ground, and only then the Hollow.
func _follow_the_line(delta: float) -> void:
	for i in _creatures.size():
		var one := _creatures[i]
		var place := _places[i]
		var at := Vector3(place.x + sin(_clock * 0.7 + i) * 1.1, NightLayout.ground(Vector2(0.0, line)) + place.y + sin(_clock * 1.3 + i * 2.0) * 0.5, line + place.z + sin(_clock * 0.4 + i * 1.3) * 1.6)
		one.visible = lit > 0.0 and at.z < NightLayout.LINE_START - 6.0
		if not one.visible:
			one.position = at
			continue
		one.position = one.position.lerp(at, 1.0 - exp(-3.0 * delta))
		one.advance(delta, sin(_clock * 0.5 + i) * 0.4, one.global_position)

## The Hollow are where the line is, without having to come there.
func settle() -> void:
	_follow_the_line(4.0)

## The memory cannot hold itself up any longer.
func shatter() -> void:
	frozen = false
	_shattered = 0.0
