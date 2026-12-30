class_name TheCenter
extends Node3D
## The Center as it looks: the crystal that held everything together, the old
## battlefield around it, the rifts that never stay shut and the pieces of all
## worlds that drift around them. What happens here is up to CenterWar.

const GROUND := preload("res://shaders/center/center_ground.gdshader")
const CRYSTAL := preload("res://shaders/center/center_crystal.gdshader")
const RIFT := preload("res://shaders/rift.gdshader")
const STONES := [Color("#8b8595", Surfaces.STONE), Color("#a2937f", Surfaces.STONE), Color("#7c8794", Surfaces.STONE), Color("#94877c", Surfaces.STONE)]
## What grew on the pieces before they came here.
const TURFS := [Color("#6f8a4c", Surfaces.MOSS), Color("#8a8a52", Surfaces.MOSS), Color("#7a5a86", Surfaces.MOSS), Color("#b0a07a", Surfaces.STONE), Color("#5f7f78", Surfaces.MOSS)]
const HOLLOW := Color("#a24dff")
const ASH := Color("#ff8a3c")

## From 0, tired, to 1, coming apart.
var unrest := 0.25
var _shown_unrest := 0.25
var _forge := BeyondForge.new(907)
var _random := RandomNumberGenerator.new()
var _crystal := Node3D.new()
var _pieces: Array[Node3D] = []
var _glass := ShaderMaterial.new()
var _ground: ShaderMaterial
var _belts: Array[Node3D] = []
var _gates: Array[MeshInstance3D] = []
var _gate_lights: Array[ShaderMaterial] = []
var _open := PackedFloat32Array()
var _lamp: Lamplight
var _clock := 0.0
var rack := Node3D.new()
var crystal_target: InteractionTarget
var rack_target: InteractionTarget

func build() -> void:
	name = "The Center"
	_random.seed = 4021
	position = Vector3(CenterLayout.CENTER.x, 0.0, CenterLayout.CENTER.y)
	_ground = Surfaces.finish(GROUND)
	_ground.set_shader_parameter("middle", CenterLayout.CENTER)
	# The land brings its own places in the world.
	var land := Node3D.new()
	add_child(land)
	land.position = -position
	CenterLayout.land().build(land, _ground)
	_raise_ruins()
	_raise_crystal()
	_open_gates()
	_scatter()
	_make_rack()
	for body: CollisionObject3D in find_children("*", "StaticBody3D", true, false):
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	show_place(false)

func show_place(here: bool) -> void:
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED

## The place in the middle of the crystal.
func heart() -> Vector3:
	return _crystal.global_position + Vector3.UP * 9.0

func gate_place(number: int) -> Vector3:
	return CenterLayout.at(CenterLayout.gate(number))

## Something comes through here: a rift opens and closes again by itself.
func open_gate(number: int, tone: Color, seconds := 2.4) -> void:
	_open[number] = maxf(_open[number], seconds)
	_gate_lights[number].set_shader_parameter("glow", tone)
	_gate_lights[number].set_shader_parameter("heart", tone.lerp(Color.WHITE, 0.8))
	_gate_lights[number].set_shader_parameter("depths", tone.darkened(0.75))

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 3600.0)
	_shown_unrest = lerpf(_shown_unrest, unrest, 1.0 - exp(-1.4 * delta))
	_glass.set_shader_parameter("unrest", _shown_unrest)
	_ground.set_shader_parameter("unrest", _shown_unrest)
	for i in _pieces.size():
		var piece := _pieces[i]
		var home: Vector3 = piece.get_meta(&"home")
		piece.position = home * (1.0 + 0.014 * sin(_clock * (0.7 + _shown_unrest) + i * 1.7)) + Vector3.UP * 0.16 * sin(_clock * 0.5 + i * 0.9)
	_crystal.rotate_y(delta * 0.05)
	_lamp.light_energy = _lamp.strength * (0.85 + 0.15 * sin(_clock * 1.6) + 0.5 * _shown_unrest)
	for i in _belts.size():
		_belts[i].rotate_y(delta * [0.045, -0.026, 0.013][i])
	for i in _gates.size():
		_open[i] = maxf(0.0, _open[i] - delta)
		var wanted := minf(1.0, _open[i] * 1.5)
		var now: float = _gates[i].get_meta(&"width", 0.0)
		now = move_toward(now, wanted, delta * 2.2)
		_gates[i].set_meta(&"width", now)
		_gates[i].visible = now > 0.01
		_gate_lights[i].set_shader_parameter("presence", now)

# --- Building ---

func _spot(place: Vector2, up := 0.0) -> Vector3:
	return Vector3(place.x, CenterLayout.height(CenterLayout.CENTER + place) + up, place.y)

func _raise_ruins() -> void:
	var works := Node3D.new()
	works.name = "Ruins"
	add_child(works)
	var number := 0
	for ruin: Array in CenterLayout.RUINS:
		var size: Vector3 = ruin[1]
		var tone: Color = STONES[number % STONES.size()]
		var stone := WorldKit.block(works, _spot(ruin[0], size.y * 0.5 - 0.25), size + Vector3(0.0, 0.5, 0.0), tone, 0.09, true)
		stone.rotation.y = deg_to_rad(ruin[2])
		if size.y > 3.0:
			# A column that broke off, with a foot and what is left of its top.
			for part: Array in [[-0.5, 1.30], [0.5, 1.22]]:
				var ring := WorldKit.block(works, _spot(ruin[0], size.y * (0.5 + part[0]) + (0.22 if part[0] < 0.0 else -0.1)), Vector3(size.x * part[1], 0.42, size.z * part[1]), tone.lightened(0.08), 0.08)
				ring.rotation.y = stone.rotation.y
			WorldKit.piece(works, _forge.loose_rock(Vector3(0.95, 1.1, 0.95)), _spot(ruin[0], size.y + 0.5), tone)
		else:
			WorldKit.moss(works, _spot(ruin[0], size.y + 0.0), Vector2(size.x, size.z) * 0.8)
		number += 1
	for ledge: Array in CenterLayout.LEDGES:
		var at := _spot(ledge[0], ledge[1])
		var size: Vector3 = ledge[2]
		WorldKit.block(works, at, size, STONES[number % STONES.size()], 0.08, true)
		var below := WorldKit.piece(works, _forge.loose_rock(Vector3(size.x * 0.40, 0.62, size.z * 0.40)), at + Vector3.DOWN * 0.22, STONES[(number + 1) % STONES.size()])
		below.rotation.y = number
		WorldKit.moss(works, at + Vector3.UP * size.y * 0.5, Vector2(size.x, size.z) * 0.9)
		number += 1
	# A low rim around the dais, with gaps where people walked.
	for i in 18:
		if i % 6 in [2, 3]:
			continue
		var stone := WorldKit.piece(works, BeyondForge.ring_stone(CenterLayout.DAIS - 0.55, CenterLayout.DAIS - 0.05, TAU / 18.0 * 0.92, 0.26), Vector3(0.0, CenterLayout.LIFT + CenterLayout.DAIS_TOP + 0.03, 0.0), STONES[i % 2 * 2])
		stone.rotation.y = i * TAU / 18.0
	# Rubble along the edge, and loose stones everywhere.
	for i in 70:
		var turn := _random.randf() * TAU
		var out := _random.randf_range(8.0, 27.5)
		var p := Vector2.from_angle(turn) * out
		if p.distance_to(CenterLayout.ARRIVAL) < 5.0 or not CenterLayout.is_free(p, 0.3):
			continue
		var size := _random.randf_range(0.12, 0.42)
		var rock := WorldKit.piece(works, _forge.loose_rock(Vector3(size, size * 0.8, size * 0.9)), _spot(p, size * 0.22), STONES[i % STONES.size()])
		rock.rotation = Vector3(_random.randf_range(-0.4, 0.4), _random.randf() * TAU, _random.randf_range(-0.4, 0.4))
	WorldKit.bake_blocks(works, null, 16.0)

## Three great pieces that still hang together, and what has already come loose.
func _raise_crystal() -> void:
	_glass.shader = CRYSTAL
	_crystal.name = "Crystal"
	_crystal.position = Vector3(0.0, CenterLayout.LIFT + CenterLayout.DAIS_TOP + CenterLayout.CRYSTAL_FOOT, 0.0)
	_crystal.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_crystal.scale = Vector3.ONE * 1.4
	add_child(_crystal)
	# foot, middle and crown: ring heights and widths, share of the whole.
	_part([Vector2(0.0, 0.05), Vector2(1.9, 1.35), Vector2(4.1, 2.05)], Vector3(0.0, 0.0, 0.0), 0.0, 0.05)
	_part([Vector2(4.5, 2.10), Vector2(7.4, 2.65), Vector2(9.8, 2.30)], Vector3(0.28, 0.1, -0.12), 0.1, -0.05)
	_part([Vector2(10.4, 2.20), Vector2(12.6, 1.55), Vector2(16.6, 0.05)], Vector3(-0.30, 0.35, 0.22), -0.05, 0.09)
	for i in 15:
		var turn := i * 2.39996
		var tall := _random.randf_range(0.8, 2.6)
		var out := _random.randf_range(3.1, 4.9)
		var shard := MeshInstance3D.new()
		shard.mesh = _prism([Vector2(0.0, 0.03), Vector2(tall * 0.38, tall * 0.17), Vector2(tall, 0.02)], 0.2)
		shard.material_override = _glass
		var home := Vector3(cos(turn) * out, _random.randf_range(1.2, 14.5), sin(turn) * out)
		shard.position = home
		shard.rotation = Vector3(_random.randf_range(-0.5, 0.5), turn, _random.randf_range(-0.6, 0.6))
		shard.set_meta(&"home", home)
		_crystal.add_child(shard)
		_pieces.append(shard)
	for shape: MeshInstance3D in _crystal.find_children("*", "MeshInstance3D", true, false):
		shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp = Lamplight.hang(self, Vector3(0.0, _crystal.position.y + 1.2, 0.0), 3.0, 21.0, 0.0, Color("#ffd9a8"))
	_lamp.by_day = true

func _part(rings: Array, home: Vector3, break_low: float, tilt: float) -> void:
	var shape := MeshInstance3D.new()
	shape.mesh = _prism(rings, break_low)
	shape.material_override = _glass
	shape.position = home
	shape.rotation.z = tilt
	shape.set_meta(&"home", home)
	_crystal.add_child(shape)
	_pieces.append(shape)

## A crystal of seven uneven sides through rings of height and width.
func _prism(rings: Array, _loose: float) -> ArrayMesh:
	const SIDES := 7
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wobble := PackedFloat32Array()
	for i in SIDES:
		wobble.append(_random.randf_range(0.84, 1.16))
	var rows := []
	for ring: Vector2 in rings:
		var row := PackedVector3Array()
		var slant := _random.randf_range(-0.10, 0.10)
		for i in SIDES:
			var turn := i * TAU / SIDES + 0.2
			row.append(Vector3(cos(turn) * ring.y * wobble[i], ring.x + cos(turn + 1.0) * ring.y * slant, sin(turn) * ring.y * wobble[i]))
		rows.append(row)
	var tall: float = rings[-1].x
	for r in rows.size() - 1:
		for i in SIDES:
			var next := (i + 1) % SIDES
			_facet(surface, [rows[r][i], rows[r + 1][i], rows[r + 1][next]], tall, [0.0, 0.0, 0.0])
			_facet(surface, [rows[r][i], rows[r + 1][next], rows[r][next]], tall, [0.0, 0.0, 0.0])
	# The faces where it broke burn.
	for cap: Array in [[rows[0], true], [rows[-1], false]]:
		var middle := Vector3.ZERO
		for point: Vector3 in cap[0]:
			middle += point / SIDES
		for i in SIDES:
			var next := (i + 1) % SIDES
			var corners := [middle, cap[0][i], cap[0][next]] if cap[1] else [middle, cap[0][next], cap[0][i]]
			_facet(surface, corners, tall, [1.0, 1.0, 1.0])
	return surface.commit()

func _facet(surface: SurfaceTool, corners: Array, tall: float, broken: Array) -> void:
	var normal: Vector3 = (corners[2] - corners[0]).cross(corners[1] - corners[0]).normalized()
	for i in 3:
		surface.set_normal(normal)
		surface.set_color(Color(1.0, 1.0, 1.0, broken[i]))
		surface.set_uv(Vector2(0.0, corners[i].y / maxf(tall, 0.1)))
		surface.add_vertex(corners[i])

## Old frames where people tried to keep a rift in one place, and the rifts.
func _open_gates() -> void:
	var works := Node3D.new()
	works.name = "Gates"
	add_child(works)
	for i in CenterLayout.GATES.size():
		var place := CenterLayout.gate(i)
		var root := Node3D.new()
		works.add_child(root)
		root.position = _spot(place)
		root.rotation.y = atan2(-place.x, -place.y)
		for k in 9:
			# Not one of them is whole anymore.
			if (k * 5 + i * 3) % 7 < 2 and k > 1:
				continue
			var stone := WorldKit.piece(root, BeyondForge.ring_stone(2.05, 2.62, 0.52, 0.62), Vector3(0.0, 1.55, 0.0), STONES[(i + k) % STONES.size()])
			stone.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, (k - 4) * 0.60 + PI)
		var light := ShaderMaterial.new()
		light.shader = RIFT
		light.set_shader_parameter("presence", 0.0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(2.8, 4.0)
		var rift := MeshInstance3D.new()
		rift.mesh = sheet
		rift.material_override = light
		rift.position = _spot(place, 1.85)
		rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rift.extra_cull_margin = 2.0
		rift.hide()
		add_child(rift)
		_gates.append(rift)
		_gate_lights.append(light)
		_open.append(0.0)
	WorldKit.bake_blocks(works, null, 16.0)

## Pieces of every world that fell apart. They all circle the crystal.
func _scatter() -> void:
	var belts := [[46.0, 74.0, 11, 2.4, 6.0], [84.0, 128.0, 12, 5.0, 12.0], [150.0, 240.0, 11, 13.0, 27.0]]
	for belt: Array in belts:
		var root := Node3D.new()
		root.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		root.position.y = CenterLayout.LIFT
		add_child(root)
		_belts.append(root)
		var works := Node3D.new()
		root.add_child(works)
		for i in int(belt[2]):
			var turn: float = (i + _random.randf_range(-0.3, 0.3)) * TAU / float(belt[2])
			var out: float = _random.randf_range(belt[0], belt[1])
			var size := _random.randf_range(belt[3], belt[4])
			var at := Vector3(cos(turn) * out, _random.randf_range(-0.16, 0.42) * out, sin(turn) * out)
			var tone: Color = STONES[_random.randi() % STONES.size()]
			var rock := WorldKit.piece(works, _forge.loose_rock(Vector3(size, size * 1.1, size * 0.85)), at, tone)
			rock.rotation.y = turn * 3.0
			var turf := WorldKit.piece(works, WorldKit.round_mesh(size * 0.80, size * 0.72, size * 0.10, 9), at + Vector3.UP * size * 0.12, TURFS[i % TURFS.size()])
			turf.rotation.y = turn * 3.0
			if i % 3 == 0:
				for k in 3:
					var tall := size * _random.randf_range(0.25, 0.7)
					WorldKit.piece(works, WorldKit.round_mesh(size * 0.07, size * 0.06, tall, 7), at + Vector3((k - 1) * size * 0.32, size * 0.15 + tall * 0.5, _random.randf_range(-0.2, 0.2) * size), tone.lightened(0.15))
		for shape: GeometryInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			shape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		WorldKit.bake_blocks(works, null, 1000.0)

## Eight weapons that somebody left behind, side by side.
func _make_rack() -> void:
	var before := WorldKit.footprints.size()
	rack.name = "Rack"
	add_child(rack)
	rack.position = _spot(CenterLayout.RACK)
	rack.rotation.y = -0.62
	var works := Node3D.new()
	rack.add_child(works)
	var wood := Color("#5d4638", Surfaces.WOOD)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(works, Vector3(side * 1.75, 0.62, 0.0), Vector3(0.14, 1.5, 0.16), wood, 0.03, true)
	for bar: Vector2 in [Vector2(1.12, 0.10), Vector2(0.34, 0.10)]:
		WorldKit.block(works, Vector3(0.0, bar.x, 0.02), Vector3(3.5, 0.11, bar.y), wood.lightened(0.06), 0.025, true)
	WorldKit.bake_blocks(works)
	WorldKit.footprints.resize(before)
	var number := 0
	for id: String in Armory.ids():
		var piece := Armory.forge(id)
		var tall: float = Armory.about(id).tip
		rack.add_child(piece)
		# Points down, leaning against the bars.
		piece.position = Vector3(-1.45 + number * 0.415, minf(tall, 1.30) + 0.06 if tall > 0.3 else 1.22, 0.13)
		piece.rotation = Vector3(0.09, 0.0, PI) if tall > 0.3 else Vector3(0.0, 0.0, 0.0)
		piece.set_meta(&"weapon", id)
		number += 1
	rack_target = _target(rack, Vector3(0.0, 0.8, 0.4), "The weapons", "Choose a weapon", 2.6)
	crystal_target = _target(self, Vector3(0.0, CenterLayout.LIFT + CenterLayout.DAIS_TOP + 0.9, 0.0), "The crystal", "Enter the war", 4.4)

func _target(parent: Node3D, at: Vector3, title: String, prompt: String, reach: float) -> InteractionTarget:
	var target := preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	target.title = title
	target.prompt = prompt
	target.speaker = CenterLayout.TITLE
	target.reach = reach
	target.position = at
	parent.add_child(target)
	return target

## Weapons that are still locked hang there as dark shapes.
func show_open(best_wave: int) -> void:
	for piece: Node in rack.get_children():
		if not piece.has_meta(&"weapon"):
			continue
		var open := Armory.is_open(str(piece.get_meta(&"weapon")), best_wave)
		for display: MeshInstance3D in piece.find_children("*", "MeshInstance3D", true, false):
			display.material_override = null if open else _shade()

static var _dark: StandardMaterial3D

static func _shade() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.albedo_color = Color("#14131c")
		_dark.roughness = 0.9
	return _dark
