class_name TheBeyond
extends Node3D
## The island where magic began. It has its own light, sky and rain and only
## exists on screen for whoever is there. Everything that moves on it follows a
## few numbers here, so the awakening can hold its breath in one place.

const GROUND := preload("res://shaders/beyond/beyond_ground.gdshader")
const RAIN := preload("res://shaders/beyond/rain.gdshader")
const SPLASH := preload("res://shaders/beyond/splash.gdshader")
const DRIFT := preload("res://shaders/beyond/drift.gdshader")
const RISING := preload("res://shaders/beyond/rising_stone.gdshader")
const CELESTIAL := preload("res://shaders/beyond/celestial.gdshader")
const ENERGY := preload("res://shaders/beyond/energy.gdshader")
const AURA := preload("res://shaders/beyond/aura.gdshader")
const SIGN := preload("res://shaders/beyond/sign.gdshader")
const DROPS := 2600
## Where the crystal hangs above the wizard.
const HEART := Vector3(0.0, 3.9, 0.0)
const HOOPS := [
	# Radius, width of the band, height above the floor, tilt, speed, signs.
	[0.95, 0.20, 3.85, 0.42, 0.40, 12], [1.35, 0.22, 3.95, -0.34, -0.27, 16], [3.70, 0.46, 7.10, 0.07, 0.10, 26]
]

signal thundered(delay: float)

## The violet that turns blue once the visitor has magic, from 0 to 1.
var awake := 0.0
## Meters the wave of the awakening has come, below 0 without one.
var wave := -1.0
## How strongly everything glows. The ritual gathers it.
var energy := 1.0
## Speed of the rain, the petals and the sparks. 0 hangs them in the air.
var flow := 1.0
var rain := 0.85
## How close the visitor is to the circle, from 0 to 1.
var presence := 0.0
var visitor: Node3D
var stonework := BeyondStonework.new()
var garden := BeyondGarden.new()
var water := BeyondWater.new()
var wizard := BeyondWizard.new()
var _forge := BeyondForge.new(611)
var _clock := 0.0
var _hoops: Array[Node3D] = []
var _heart: MeshInstance3D
var _ribbons: Array[MeshInstance3D] = []
var _streams: Array[MeshInstance3D] = []
var _splashes: MultiMeshInstance3D
var _rain: MultiMeshInstance3D
var _drift: MultiMeshInstance3D
var _rising: ShaderMaterial
var _bolts: Array[ShaderMaterial] = []
var _bolt := 0
var _flash := 0.0
var _next_flash := 5.0
var _random := RandomNumberGenerator.new()
var _mood: SkyMood
var _air: Environment
var _mirror := 0.0

func build(mood: SkyMood, air: Environment) -> void:
	_mood = mood
	_air = air
	_random.seed = 77
	ValleyGround.find_isle(BeyondLayout.ID).build(self, Surfaces.finish(GROUND))
	for part: Array in [[stonework, "Stonework"], [garden, "Garden"], [water, "Water"]]:
		(part[0] as Node3D).name = part[1]
		add_child(part[0])
	stonework.build(_forge)
	garden.build(_forge)
	water.fill()
	_heart_of_magic()
	wizard.name = "Wizard"
	wizard.position = BeyondLayout.platform_center()
	add_child(wizard)
	_weather()
	_sky()
	_far_isles()
	for display: VisualInstance3D in find_children("*", "GeometryInstance3D", true, false):
		if not display.name.begins_with("Ground_"):
			display.layers |= BeyondWater.MIRROR_LAYER
	for hidden: VisualInstance3D in [_rain, _splashes, _drift, water.get_node("Pools")]:
		hidden.layers = 1
	# Work stops while nobody is here, but the ground stays solid.
	for body: CollisionObject3D in find_children("*", "StaticBody3D", true, false):
		body.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	show_place(false)

## On when somebody is here. Colliders stay, pictures and work go.
func show_place(here: bool) -> void:
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	water.reflect(_mirror if here else 0.0, _air)
	if here:
		_process(0.0)

## What the picture quality leaves room for: the size of the mirror image and
## the share of the drops.
func set_detail(mirror: float, drops: float) -> void:
	_mirror = mirror
	water.reflect(mirror if visible else 0.0, _air)
	_rain.multimesh.visible_instance_count = int(DROPS * drops)
	_drift.multimesh.visible_instance_count = int(_drift.multimesh.instance_count * drops)

func orbit(share: float) -> void:
	_rising.set_shader_parameter("orbit", share)

func heart_place() -> Vector3:
	return _heart.global_position

func _process(delta: float) -> void:
	_clock = fposmod(_clock + delta * flow, 3600.0)
	wizard.watcher = visitor
	if visitor != null:
		var away := Vector2(visitor.global_position.x, visitor.global_position.z).distance_to(BeyondLayout.CENTER)
		presence = lerpf(presence, smoothstep(17.0, 4.0, away), 1.0 - exp(-delta * 1.6))
	for i in _hoops.size():
		var traits: Array = HOOPS[i]
		var hoop := _hoops[i]
		var spin: float = traits[4] * (1.0 + presence * 0.8 + maxf(energy - 1.0, 0.0) * 3.0)
		hoop.rotate_object_local(Vector3.UP, delta * spin)
		hoop.position.y = traits[2] + sin(_clock * 0.6 + i * 1.4) * 0.10
	_heart.rotate_y(delta * 0.4)
	for i in _ribbons.size():
		_ribbons[i].rotate_y(delta * (0.30 + 0.07 * i) * (1.0 + maxf(energy - 1.0, 0.0) * 2.0))
	_heart.position.y = HEART.y + sin(_clock * 0.8) * 0.12
	for stream in _streams:
		stream.set_instance_shader_parameter(&"power", 0.35 + 0.65 * presence + maxf(energy - 1.0, 0.0))
	for lamp in stonework.magic_lamps:
		lamp.light_color = BeyondStonework.VIOLET.lerp(Color("#3fb2ff"), awake)
		lamp.light_energy = lamp.strength * energy * (0.92 + 0.08 * sin(_clock * 7.0 + lamp.position.x))
	_storm(delta)
	RenderingServer.global_shader_parameter_set(&"awakening", Vector4(awake, wave, energy, presence))
	RenderingServer.global_shader_parameter_set(&"rain_beat", Vector4(_clock, flow, rain, _flash))
	water.follow(_air)

## Lightning far away. The thunder comes later.
func _storm(delta: float) -> void:
	_next_flash -= delta * flow
	if _next_flash <= 0.0:
		_next_flash = _random.randf_range(6.0, 17.0)
		_bolt = _random.randi() % _bolts.size()
		_bolts[_bolt].set_shader_parameter("bolt_seed", _random.randf() * 40.0)
		_flash = 1.0
		thundered.emit(_random.randf_range(1.4, 3.6))
	var before := _flash
	_flash = maxf(0.0, _flash - delta * 1.9)
	if before > 0.0:
		var flicker := _flash * (0.55 + 0.45 * sin(_flash * 38.0))
		_bolts[_bolt].set_shader_parameter("bolt", flicker * 1.5)
		_mood.flash = flicker

func _heart_of_magic() -> void:
	var middle := Node3D.new()
	middle.name = "Heart"
	middle.position = BeyondLayout.platform_center()
	middle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(middle)
	_heart = MeshInstance3D.new()
	_heart.mesh = _forge.shard(1.15, 0.21)
	_heart.position = HEART
	_heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bright := _forge.amethyst().duplicate() as ShaderMaterial
	bright.set_shader_parameter("strength", 2.1)
	_heart.material_override = bright
	middle.add_child(_heart)
	var signs := Surfaces.finish(SIGN)
	signs.set_shader_parameter("pace", 0.2)
	for i in HOOPS.size():
		var traits: Array = HOOPS[i]
		var hoop := Node3D.new()
		hoop.position.y = traits[2]
		hoop.rotation = Vector3(traits[3], i * 1.9, traits[3] * 0.6)
		var band := MeshInstance3D.new()
		band.mesh = BeyondForge.sign_ring(traits[0], traits[1], 0.0, TAU, traits[5], 4 + i * 3, 0.9, 1.0, true)
		band.material_override = signs
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hoop.add_child(band)
		middle.add_child(hoop)
		_hoops.push_back(hoop)
	var lamp := Lamplight.hang(middle, Vector3(0.0, 3.4, 1.0), 3.4, 13.0, 0.0, BeyondStonework.VIOLET)
	lamp.by_day = true
	stonework.magic_lamps.push_back(lamp)
	var front := Lamplight.hang(middle, Vector3(0.5, 2.2, 2.7), 3.6, 5.2, 0.0, Color("#c9a4ff"))
	front.by_day = true
	stonework.magic_lamps.push_back(front)
	_aura(middle)
	var sheet := _sheet(12)
	var finish := ShaderMaterial.new()
	finish.shader = ENERGY
	sheet.surface_set_material(0, finish)
	var top := middle.position + HEART
	for i in stonework.sources.size():
		var from := stonework.sources[i]
		var shard := MeshInstance3D.new()
		shard.mesh = _forge.shard(0.62, 0.13)
		shard.material_override = bright
		shard.position = from
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shard)
		var stream := MeshInstance3D.new()
		stream.name = "Stream %d" % i
		stream.mesh = sheet
		var way := top - from
		var side := way.cross(Vector3.UP).normalized() * 0.17
		stream.transform = Transform3D(Basis(side, way, side.cross(way).normalized()), from)
		stream.extra_cull_margin = 1.5
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stream.set_instance_shader_parameter(&"seed", i * 1.7)
		add_child(stream)
		_streams.push_back(stream)

## Ribbons around the wizard, a glow behind him and a beam to the clouds.
func _aura(parent: Node3D) -> void:
	var finish := ShaderMaterial.new()
	finish.shader = AURA
	const PARTS := 40
	for i in 3:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_color(Color.BLACK)
		for part in PARTS:
			for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var along := (part + corner.x) / PARTS
				var turn := along * TAU * 0.92 + i * TAU / 3.0
				var away := 1.62 + 0.30 * sin(along * PI) + i * 0.10
				surface.set_uv(Vector2(along, corner.y))
				surface.add_vertex(Vector3(cos(turn) * away, 0.35 + along * (0.9 + i * 0.25) + (corner.y - 0.5) * 0.34, sin(turn) * away))
		var ribbon := MeshInstance3D.new()
		ribbon.mesh = surface.commit()
		ribbon.material_override = finish
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(ribbon)
		_ribbons.push_back(ribbon)
	for card: Array in [[0.5, Rect2(-1.3, 0.0, 2.6, 34.0), Vector3(0.0, 0.1, 0.0)], [1.0, Rect2(-3.0, -3.0, 6.0, 6.0), Vector3(0.0, 1.75, 0.0)]]:
		var surface := SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_color(Color(card[0], 0.0, 0.0))
		var size: Rect2 = card[1]
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			surface.set_uv(corner)
			surface.set_uv2(size.position + size.size * corner)
			surface.add_vertex(Vector3(size.position.x + size.size.x * corner.x, size.position.y + size.size.y * corner.y, 0.0))
		var display := MeshInstance3D.new()
		display.mesh = surface.commit()
		display.material_override = finish
		display.position = card[2]
		display.extra_cull_margin = 3.0
		display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(display)

## A strip from 0 to 1 along Y, one meter to both sides.
func _sheet(parts: int) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var up := (part + corner.y) / parts
			surface.set_uv(Vector2(corner.x, 1.0 - up))
			surface.add_vertex(Vector3(corner.x * 2.0 - 1.0, up, 0.0))
	return surface.commit()

func _weather() -> void:
	_rain = _swarm(DROPS, _card(RAIN), "Rain")
	_drift = _swarm(420, _card(DRIFT), "Petals and sparks")
	var pebble := SurfaceTool.new()
	pebble.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radial_segments = 6
	ball.rings = 2
	ball.radius = 0.7
	ball.height = 1.3
	pebble.append_from(ball, 0, Transform3D.IDENTITY)
	var stones := _swarm(46, pebble.commit(), "Rising stones")
	_rising = ShaderMaterial.new()
	_rising.shader = RISING
	stones.material_override = _rising
	# Splashes keep their spot. Most of them lie where people walk.
	var spots: Array[Transform3D] = []
	for i in 1500:
		var p := Vector2.from_angle(i * 2.39996) * 24.0 * sqrt(i / 1500.0)
		p += Vector2(_random.randf_range(-0.3, 0.3), _random.randf_range(-0.3, 0.3))
		var y := BeyondLayout.WATER if BeyondLayout.pool_edge(p) < 0.0 and p.length() > BeyondLayout.PLATFORM_FOOT else BeyondLayout.floor_at(p)
		spots.push_back(Transform3D(Basis.IDENTITY, Vector3(BeyondLayout.CENTER.x + p.x, y + 0.01, BeyondLayout.CENTER.y + p.y)))
	_splashes = _swarm(spots.size(), _card(SPLASH), "Splashes", spots)

func _card(shader: Shader) -> Mesh:
	var card := QuadMesh.new()
	var finish := ShaderMaterial.new()
	finish.shader = shader
	card.material = finish
	return card

func _swarm(count: int, mesh: Mesh, title: String, places: Array[Transform3D] = []) -> MultiMeshInstance3D:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = mesh
	batch.instance_count = count
	for i in count:
		batch.set_instance_transform(i, Transform3D.IDENTITY if places.is_empty() else places[i])
		batch.set_instance_custom_data(i, Color(_random.randf(), _random.randf(), _random.randf(), _random.randf()))
	var display := MultiMeshInstance3D.new()
	display.name = title
	display.multimesh = batch
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The shader decides where they are.
	display.custom_aabb = AABB(Vector3(BeyondLayout.CENTER.x - 45.0, -10.0, BeyondLayout.CENTER.y - 45.0), Vector3(90.0, 50.0, 90.0))
	add_child(display)
	return display

func _sky() -> void:
	_heaven(Vector3(150.0, 205.0, -560.0), 330.0, 0.0, "Celestial ring")
	_heaven(Vector3(-250.0, 236.0, -520.0), 118.0, 0.5, "Moon")
	for i in 3:
		var at: Vector3 = [Vector3(-420.0, 95.0, -430.0), Vector3(330.0, 90.0, -520.0), Vector3(-90.0, 100.0, -640.0)][i]
		_bolts.push_back(_heaven(at, 210.0, 1.0, "Lightning %d" % i))

func _heaven(at: Vector3, size: float, kind: float, title: String) -> ShaderMaterial:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		surface.set_color(Color(kind, 0.0, 0.0))
		surface.set_uv(corner)
		surface.add_vertex(Vector3((corner.x - 0.5) * size, (0.5 - corner.y) * size, 0.0))
	var display := MeshInstance3D.new()
	display.name = title
	display.mesh = surface.commit()
	var finish := Surfaces.finish(CELESTIAL)
	finish.render_priority = -20
	display.material_override = finish
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	var place := Vector3(BeyondLayout.CENTER.x + at.x, at.y, BeyondLayout.CENTER.y + at.z)
	var eye := Vector3(BeyondLayout.CENTER.x, 12.0, BeyondLayout.CENTER.y)
	display.transform = Transform3D(Basis.looking_at(eye - place, Vector3.UP, true), place)
	return finish

## Pieces of the same world, too far away to reach.
func _far_isles() -> void:
	var far := Node3D.new()
	far.name = "Far isles"
	add_child(far)
	for isle: Array in [[Vector3(-62.0, 2.0, -78.0), 13.0, 0], [Vector3(74.0, 9.0, -92.0), 17.0, 1], [Vector3(-128.0, 22.0, -42.0), 20.0, 1], [Vector3(24.0, -4.0, -148.0), 24.0, 0],
			[Vector3(135.0, 30.0, -30.0), 22.0, 0], [Vector3(-60.0, 34.0, -190.0), 26.0, 1], [Vector3(70.0, 4.0, 88.0), 19.0, 1], [Vector3(-84.0, 14.0, 72.0), 17.0, 0], [Vector3(-14.0, 44.0, -240.0), 20.0, 0]]:
		_far_isle(far, isle[0], isle[1], isle[2])
	for piece: GeometryInstance3D in far.find_children("*", "MeshInstance3D", true, false):
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WorldKit.bake_blocks(far, null, 70.0)

func _far_isle(parent: Node3D, at: Vector3, size: float, kind: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(BeyondLayout.CENTER.x + at.x, at.y, BeyondLayout.CENTER.y + at.z)
	# Turned to the visitor.
	root.rotation.y = atan2(-at.x, -at.z)
	parent.add_child(root)
	WorldKit.piece(root, _forge.loose_rock(Vector3(size, size * 1.25, size * 0.8)), Vector3.ZERO, BeyondForge.BLACK_STONE)
	WorldKit.piece(root, _forge.loose_rock(Vector3(size * 0.55, size * 0.9, size * 0.5)), Vector3(size * 0.75, -size * 0.14, size * 0.1), BeyondForge.BLACK_STONE)
	var top := size * 0.08
	if kind == 1:
		for i in 11:
			if i in [2, 8]:
				continue
			var turn := (i - 5) * 0.46
			var stone := WorldKit.piece(root, BeyondForge.ring_stone(size * 0.30, size * 0.40, 0.45, size * 0.12, 0.2), Vector3(-size * 0.15, top + size * 0.30, 0.0), BeyondForge.PALE_STONE)
			stone.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, turn)
	for i in 4:
		var tall := size * _random.randf_range(0.14, 0.42)
		var p := Vector3(size * (-0.55 + i * 0.36), top + tall * 0.5, _random.randf_range(-0.2, 0.1) * size)
		WorldKit.piece(root, WorldKit.round_mesh(size * 0.045, size * 0.038, tall, 8), p, BeyondForge.PALE_STONE)
	for i in 5:
		var p := Vector3(_random.randf_range(-0.7, 0.8) * size, top, _random.randf_range(-0.1, 0.5) * size)
		var tall := size * _random.randf_range(0.10, 0.18)
		WorldKit.piece(root, WorldKit.round_mesh(size * 0.014, size * 0.009, tall, 5), p + Vector3.UP * tall * 0.5, BeyondForge.BLACK_STONE)
		WorldKit.piece(root, _forge.loose_rock(Vector3(size * 0.10, size * 0.05, size * 0.10)), p + Vector3.UP * tall, Color(["#6a3a86", "#8a3f7c", "#4d4286"][i % 3], Surfaces.CANOPY))
	var out := Vector3(0.0, 0.0, 1.0).rotated(Vector3.UP, root.rotation.y)
	water.far_fall(root.position + out * size * 0.80 + Vector3(out.z, 0.0, -out.x) * size * 0.22, Vector2(out.x, out.z), size * 0.16)
