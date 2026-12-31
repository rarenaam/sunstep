class_name TheCenter
extends Node3D
## The Center as it looks: the great arena from the Sunstep kit, with the crystal
## that held everything together above it, the rifts that never stay shut and the
## worlds that drift around them. What happens here is up to CenterWar. The arena
## itself comes from tools/bake_centre.gd.

const ARENA := preload("res://assets/centre/centre.scn")
const RIFT := preload("res://shaders/rift.gdshader")
const BEAM := preload("res://shaders/essence_beam.gdshader")
const FINISHES := {
	"stone": preload("res://shaders/center/centre_stone.gdshader"), "heart": preload("res://shaders/center/centre_heart.gdshader"),
	"vault": preload("res://shaders/center/centre_vault.gdshader"), "globe": preload("res://shaders/center/centre_globe.gdshader")
}
const TEXTURES := {
	"afterlight": preload("res://assets/centre/afterlight.webp"), "gneiss": preload("res://assets/centre/gneiss.webp"),
	"gneiss_relief": preload("res://assets/centre/gneiss_relief.webp"), "striae": preload("res://assets/centre/striae.webp"),
	"orphan": preload("res://assets/centre/orphan.webp")
}
const HOLLOW := Color("#a24dff")
const ASH := Color("#ff8a3c")
## What a slow computer leaves out: nobody misses it.
const EXTRAS := ["Dust", "Scree", "LostCapital"]

## From 0, tired, to 1, coming apart.
var unrest := 0.25
var rack := Node3D.new()
var crystal_target: InteractionTarget
var rack_target: InteractionTarget
var _shown_unrest := 0.25
var _surge := 1000.0
var _random := RandomNumberGenerator.new()
var _forge := BeyondForge.new(907)
var _arena: Node3D
var _heart: Node3D
var _finishes := {}
var _gates: Array[MeshInstance3D] = []
var _gate_lights: Array[ShaderMaterial] = []
var _open := PackedFloat32Array()
var _lamp: Lamplight
var _shard := MeshInstance3D.new()
var _beam: ShaderMaterial
var _leaves: GPUParticles3D
var _clock := 0.0

func build() -> void:
	name = "The Center"
	_random.seed = 4021
	position = Vector3(CenterLayout.CENTER.x, 0.0, CenterLayout.CENTER.y)
	for name: String in FINISHES:
		var material := ShaderMaterial.new()
		material.shader = FINISHES[name]
		for uniform: Dictionary in material.shader.get_shader_uniform_list():
			if TEXTURES.has(uniform.name):
				material.set_shader_parameter(uniform.name, TEXTURES[uniform.name])
		_finishes[name] = material
	_finishes.stone.set_shader_parameter("middle", Vector3(CenterLayout.CENTER.x, CenterLayout.LIFT, CenterLayout.CENTER.y))
	_raise_arena()
	_raise_ruins()
	_hang_splinter()
	_open_gates()
	_shed_leaves()
	_make_rack()
	for body: CollisionObject3D in find_children("*", "StaticBody3D", true, false):
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	show_place(false)

func show_place(here: bool) -> void:
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED

## How much of the far scenery is drawn, for PictureQuality.
func set_detail(level: int) -> void:
	for piece: Node in _arena.get_children():
		if EXTRAS.any(func(start: String) -> bool: return str(piece.name).begins_with(start)):
			(piece as Node3D).visible = level > PictureQuality.LOW
	_leaves.visible = level > PictureQuality.LOW

## The place in the middle of the crystal.
func heart() -> Vector3:
	return _heart.global_position

func gate_place(number: int) -> Vector3:
	return CenterLayout.at(CenterLayout.gate(number))

## A ring of light runs from the middle to the edge: something begins.
func pulse(tone: Color) -> void:
	_surge = 0.0
	_finishes.stone.set_shader_parameter("surge_tint", tone)

## Something comes through here: a rift opens and closes again by itself.
func open_gate(number: int, tone: Color, seconds := 2.4) -> void:
	_open[number] = maxf(_open[number], seconds)
	_gate_lights[number].set_shader_parameter("glow", tone)
	_gate_lights[number].set_shader_parameter("heart", tone.lerp(Color.WHITE, 0.8))
	_gate_lights[number].set_shader_parameter("depths", tone.darkened(0.75))

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta, 3600.0)
	_shown_unrest = lerpf(_shown_unrest, unrest, 1.0 - exp(-1.4 * delta))
	for material: ShaderMaterial in _finishes.values():
		material.set_shader_parameter("unrest", _shown_unrest)
	if _surge < 60.0:
		_surge += delta * 26.0
		_finishes.stone.set_shader_parameter("surge", _surge)
	_shard.rotate_y(delta * 0.5)
	_shard.position.y = CenterLayout.LIFT + 1.42 + 0.07 * sin(_clock * 1.3)
	_beam.set_shader_parameter("surge", 0.35 * _shown_unrest)
	_lamp.light_energy = _lamp.strength * (0.85 + 0.12 * sin(_clock * 1.6) + 0.4 * _shown_unrest)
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
	return Vector3(place.x, CenterLayout.LIFT + up, place.y)

func _raise_arena() -> void:
	_arena = ARENA.instantiate()
	_arena.position.y = CenterLayout.LIFT
	_arena.rotation.y = deg_to_rad(CenterLayout.TURN)
	add_child(_arena)
	_arena.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_heart = _arena.get_node("Heart_of_the_Universe")
	var loose := _finishes.heart.duplicate() as ShaderMaterial
	loose.set_shader_parameter("loose", true)
	_finishes["loose"] = loose
	for shape: MeshInstance3D in _arena.find_children("*", "MeshInstance3D", true, false):
		if shape.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		for i in shape.mesh.get_surface_count():
			shape.set_surface_override_material(i, _finishes["loose" if shape.name == &"Splinters" else str((shape.mesh as ArrayMesh).surface_get_name(i))])
	var floor_shape := CylinderShape3D.new()
	floor_shape.radius = CenterLayout.EDGE
	floor_shape.height = 4.0
	WorldKit.collider(self, floor_shape, _spot(Vector2.ZERO, -2.0))
	# Cool light from the crystal on whoever stands below it.
	_lamp = Lamplight.hang(self, _spot(Vector2.ZERO, 7.5), 2.4, 36.0, 0.0, Color("#6fd2ff"))
	_lamp.by_day = true

func _raise_ruins() -> void:
	var mason := CentreMason.new()
	for ruin: Array in CenterLayout.RUINS:
		var size: Vector3 = ruin[1]
		var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(ruin[2])), _spot(ruin[0]))
		if size.y > 3.0:
			mason.column(frame, size, _forge.loose_rock(Vector3(size.x * 0.52, 0.8, size.z * 0.52)))
		else:
			mason.wall(frame, size)
		var shape := BoxShape3D.new()
		shape.size = size + Vector3(0.0, 0.4, 0.0)
		var body := WorldKit.collider(self, shape, _spot(ruin[0], size.y * 0.5 - 0.2))
		body.rotation.y = frame.basis.get_euler().y
		# What broke off lies around it.
		for i in 4:
			var turn := _random.randf() * TAU
			var out: Vector2 = ruin[0] + Vector2.from_angle(turn) * (maxf(size.x, size.z) * 0.5 + _random.randf_range(0.3, 1.1))
			var wide := _random.randf_range(0.10, 0.30)
			if CenterLayout.is_free(out, 0.1):
				mason.add(_forge.loose_rock(Vector3(wide, wide * 0.8, wide * 0.9)), Transform3D(Basis(Vector3.UP, turn), _spot(out, wide * 0.25)), CentreMason.GRAY, CentreMason.STONE, 0.5)
	for ledge: Array in CenterLayout.LEDGES:
		var size: Vector3 = ledge[2]
		var at := _spot(ledge[0], ledge[1])
		mason.ledge(Transform3D(Basis.IDENTITY, at), size, _forge.loose_rock(Vector3(size.x * 0.42, 0.9, size.z * 0.42)))
		var shape := BoxShape3D.new()
		shape.size = size
		WorldKit.collider(self, shape, at)
		var drop := MeshInstance3D.new()
		drop.mesh = CentreMason.splinter(1.5, 0.22, _random)
		drop.material_override = _finishes.heart
		drop.position = at + Vector3.DOWN * 1.35
		add_child(drop)
	# Frames where people tried to keep a rift in one place. None is whole.
	for i in CenterLayout.GATES.size():
		var place := CenterLayout.gate(i)
		var root := Transform3D(Basis(Vector3.UP, atan2(-place.x, -place.y)), _spot(place))
		for k in 9:
			if k == 2 + (i * 5) % 6:
				continue
			var way := Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, (k - 4) * 0.60 + PI)
			mason.add(BeyondForge.ring_stone(2.30, 2.95, 0.54, 0.66), root * Transform3D(way, Vector3(0.0, 1.75, 0.0)), CentreMason.NIGHT if k % 2 == 0 else CentreMason.GRAY, CentreMason.STONE, 0.8)
			mason.add(BeyondForge.ring_stone(2.24, 2.36, 0.50, 0.30, 0.02), root * Transform3D(way, Vector3(0.0, 1.75, 0.0)), CentreMason.GOLD, CentreMason.BRASS, 0.8)
	var ruins := mason.finish(_finishes.stone)
	ruins.name = "Ruins"
	add_child(ruins)

## A splinter of the crystal hangs low enough to touch.
func _hang_splinter() -> void:
	_shard.name = "Splinter"
	_shard.mesh = CentreMason.splinter(1.7, 0.27, _random)
	_shard.material_override = _finishes.heart
	_shard.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_shard.position = _spot(Vector2.ZERO, 1.42)
	add_child(_shard)
	_beam = ShaderMaterial.new()
	_beam.shader = BEAM
	_beam.set_shader_parameter("life", 0.55)
	_beam.set_shader_parameter("tint", Color("#38b8ff"))
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.5, 12.0)
	var beam := MeshInstance3D.new()
	beam.mesh = sheet
	beam.material_override = _beam
	beam.position = _spot(Vector2.ZERO, 6.0)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	crystal_target = _target(self, _spot(Vector2.ZERO, 0.9), "The crystal", "Enter the war", 3.4)

func _open_gates() -> void:
	for i in CenterLayout.GATES.size():
		var light := ShaderMaterial.new()
		light.shader = RIFT
		light.set_shader_parameter("presence", 0.0)
		var sheet := QuadMesh.new()
		sheet.size = Vector2(3.2, 4.5)
		var rift := MeshInstance3D.new()
		rift.mesh = sheet
		rift.material_override = light
		rift.position = _spot(CenterLayout.gate(i), 2.05)
		rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rift.extra_cull_margin = 2.0
		rift.hide()
		add_child(rift)
		_gates.append(rift)
		_gate_lights.append(light)
		_open.append(0.0)

## A leaf now and then, from the trees along the edge.
func _shed_leaves() -> void:
	var fall := ParticleProcessMaterial.new()
	fall.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	fall.emission_ring_axis = Vector3.UP
	fall.emission_ring_radius = 47.0
	fall.emission_ring_inner_radius = 26.0
	fall.emission_ring_height = 3.0
	fall.direction = Vector3(-1.0, -0.4, 0.3)
	fall.spread = 25.0
	fall.initial_velocity_min = 0.5
	fall.initial_velocity_max = 1.3
	fall.gravity = Vector3(-0.05, -0.22, 0.03)
	fall.angle_max = 360.0
	fall.angular_velocity_min = -70.0
	fall.angular_velocity_max = 70.0
	fall.scale_min = 0.6
	fall.turbulence_enabled = true
	fall.turbulence_noise_strength = 0.5
	fall.turbulence_noise_scale = 3.0
	fall.color = Color("#d8742c")
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	paint.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var leaf := PrismMesh.new()
	leaf.size = Vector3(0.13, 0.20, 0.004)
	leaf.material = paint
	_leaves = GPUParticles3D.new()
	_leaves.name = "Leaves"
	_leaves.amount = 60
	_leaves.lifetime = 9.0
	_leaves.preprocess = 9.0
	_leaves.process_material = fall
	_leaves.draw_pass_1 = leaf
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leaves.position = _spot(Vector2.ZERO, 6.0)
	_leaves.visibility_aabb = AABB(Vector3(-50, -9, -50), Vector3(100, 14, 100))
	add_child(_leaves)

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
