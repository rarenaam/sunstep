class_name BeyondStonework
extends Node3D
## Everything somebody once built in The Beyond: the circle and its steps, the
## broken arches, pillars, lanterns, bowls of fire, banners and chains.

const FLOOR := preload("res://shaders/beyond/rune_floor.gdshader")
const SIGN := preload("res://shaders/beyond/sign.gdshader")
const FLAME := preload("res://shaders/beyond/flame.gdshader")
const BANNER := preload("res://shaders/beyond/banner.gdshader")
const STEPS := 4
const ARCH := Vector2(0.0, -11.2)
const ARCH_HEIGHT := BeyondLayout.PLATFORM_TOP + 3.7
const AMBER := Color("#ffb066")
const VIOLET := Color("#a45cff")

var forge: BeyondForge
## Where the streams of energy start: on top of the four pillars that stand.
var sources := PackedVector3Array()
## Lamps with magic in them. They turn blue at the awakening.
var magic_lamps: Array[Lamplight] = []
var _signs := Surfaces.finish(SIGN)
var _cloth := Surfaces.finish(BANNER)
var _links: Array[Transform3D] = []
var _flames: Array[Transform3D] = []
var _bowls: Array[Transform3D] = []
var _random := RandomNumberGenerator.new()

func build(shapes: BeyondForge) -> void:
	forge = shapes
	_random.seed = 1207
	_circle()
	_great_arch()
	for turn: float in [32.0, 74.0, 114.0, 152.0]:
		_pillar(turn, 3.5 if turn < 40.0 else 4.8, false)
		_pillar(-turn, 3.5 if turn < 40.0 else 4.8, turn in [74.0, 152.0])
	_small_arch(Vector2(-16.8, -7.2), 0.9, 2.3)
	_small_arch(Vector2(18.2, -5.0), -1.0, 2.0)
	for stone: Array in [[Vector2(-7.4, 16.6), 0.5, 2.3, 7], [Vector2(7.4, 16.6), -0.4, 1.7, 9], [Vector2(-13.8, 9.3), 0.9, 2.7, 4],
			[Vector2(15.0, 7.6), -0.9, 2.2, 12], [Vector2(-8.4, -14.2), 0.3, 2.9, 5], [Vector2(9.0, -14.6), -0.3, 2.5, 8]]:
		_standing_stone(stone[0], stone[1], stone[2], stone[3])
	for pole: Array in [[Vector2(-5.0, 15.2), 0.22, 3], [Vector2(5.3, 15.0), -0.20, 1], [Vector2(-7.9, -9.6), 0.3, 2], [Vector2(8.1, -9.4), -0.3, 3]]:
		_banner(pole[0], pole[1], pole[2])
	for post: Array in [[Vector2(-2.05, 17.6), 1.0], [Vector2(2.2, 15.6), -1.0], [Vector2(-12.2, 13.4), 1.0], [Vector2(12.4, -3.4), -1.0]]:
		_lantern(post[0], post[1])
	for bowl: Vector2 in [Vector2(-2.55, 14.0), Vector2(2.55, 14.0), Vector2(-6.4, -8.0), Vector2(6.4, -8.0)]:
		_fire_bowl(bowl)
	_candles()
	_chains()
	WorldKit.bake_blocks(self, null, 14.0)
	_batch(BeyondForge.link(), _links, "Chains")
	_fires(_flames, 0.0, "Candle flames")
	_fires(_bowls, 1.0, "Violet fire")

func _place(p: Vector2, up := 0.0) -> Vector3:
	return BeyondLayout.at(p, up)

func _circle() -> void:
	var middle := BeyondLayout.platform_center()
	var disc := SurfaceTool.new()
	disc.begin(Mesh.PRIMITIVE_TRIANGLES)
	disc.set_material(Surfaces.finish(FLOOR))
	disc.set_normal(Vector3.UP)
	for i in 72:
		disc.add_vertex(Vector3.ZERO)
		disc.add_vertex(Vector3(cos(i * TAU / 72), 0.0, sin(i * TAU / 72)) * 5.02)
		disc.add_vertex(Vector3(cos((i + 1) * TAU / 72), 0.0, sin((i + 1) * TAU / 72)) * 5.02)
	var floor := MeshInstance3D.new()
	floor.name = "Rune floor"
	floor.mesh = disc.commit()
	floor.position = middle
	floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor)
	var rise := (BeyondLayout.PLATFORM_TOP - BeyondLayout.LIFT - 0.05) / STEPS
	var tread := (BeyondLayout.PLATFORM_FOOT - BeyondLayout.PLATFORM) / STEPS
	for step in STEPS + 1:
		var outer := BeyondLayout.PLATFORM_FOOT - step * tread
		var inner := outer - tread - 0.12
		var top := BeyondLayout.LIFT + 0.05 + minf(step + 0.5, STEPS) * rise
		if step == STEPS:
			top += 0.035
			inner = 5.0
		var count := 34 - step * 3
		for i in count:
			var turn := (i + 0.5 * (step % 2)) * TAU / count
			var tall := rise + 0.75
			var uneven := _random.randf_range(-0.018, 0.012)
			var stone := WorldKit.piece(self, BeyondForge.ring_stone(inner, outer + _random.randf_range(-0.03, 0.02), TAU / count * 0.985, tall, 0.045),
				Vector3(middle.x, top - tall * 0.5 + uneven, middle.z), BeyondForge.BLACK_STONE.lightened(_random.randf_range(-0.02, 0.09)))
			stone.rotation.y = turn
	# One slope under all steps, so nobody stumbles.
	var slope := PackedVector3Array()
	for i in 32:
		var out := Vector3(cos(i * TAU / 32), 0.0, sin(i * TAU / 32))
		slope.push_back(out * BeyondLayout.PLATFORM_FOOT + Vector3.UP * (BeyondLayout.LIFT + 0.05 - BeyondLayout.PLATFORM_TOP))
		slope.push_back(out * BeyondLayout.PLATFORM)
		slope.push_back(out * BeyondLayout.PLATFORM_FOOT + Vector3.UP * (BeyondLayout.LIFT - 1.0 - BeyondLayout.PLATFORM_TOP))
	var shape := ConvexPolygonShape3D.new()
	shape.points = slope
	WorldKit.collider(self, shape, middle)

## A ring of cut stone that stands on its edge. Some of it fell down.
func _ring(at: Vector3, yaw: float, inner: float, outer: float, thick: float, count: int, missing: Array, first: int) -> Node3D:
	var ring := Node3D.new()
	ring.position = at
	ring.rotation.y = yaw
	add_child(ring)
	var ground := ValleyGround.height(at.x, at.z) - at.y
	var angle := TAU / count
	for i in count:
		var turn := i * angle
		if i in missing or cos(turn) * outer < ground - 0.9:
			continue
		var proud := 0.045 if i % 4 == 0 else 0.0
		var stone := WorldKit.piece(ring, BeyondForge.ring_stone(inner - proud * 0.6, outer + proud * 1.6 + _random.randf_range(-0.05, 0.05), angle * 0.985, thick + proud * 1.6, 0.06),
			Vector3.ZERO, (BeyondForge.PALE_STONE if i % 4 == 0 else BeyondForge.BLACK_STONE).lightened(_random.randf_range(0.0, 0.08)))
		stone.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, turn)
		if cos(turn) * inner < ground + 2.6:
			var shape := BoxShape3D.new()
			shape.size = Vector3(angle * (inner + outer) * 0.5, thick, outer - inner)
			WorldKit.collider(stone, shape, Vector3(0.0, 0.0, (inner + outer) * 0.5))
		if i % 4 != 0:
			for side: float in [1.0, -1.0]:
				var band := MeshInstance3D.new()
				band.mesh = BeyondForge.sign_ring((inner + outer) * 0.5, (outer - inner) * 0.50, PI * 0.5 - turn + angle * 0.42, PI * 0.5 - turn - angle * 0.42, 1, 4 + (first + i * 5) % 12, 0.95, 0.0)
				band.material_override = _signs
				band.position.z = side * (thick * 0.5 + 0.012)
				band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				ring.add_child(band)
	return ring

func _great_arch() -> void:
	var at := _place(ARCH)
	at.y = ARCH_HEIGHT
	var ring := _ring(at, 0.0, 4.9, 6.15, 1.15, 32, [3, 4, 5, 6, 24], 2)
	# Two pieces hang where they broke off.
	for loose: Array in [[4, 0.9, 0.35], [6, 1.3, -0.4]]:
		var turn: float = loose[0] * TAU / 32.0
		var stone := WorldKit.piece(ring, BeyondForge.ring_stone(4.95, 6.05, TAU / 34.0, 1.1, 0.07), Vector3(sin(turn), cos(turn), 0.0) * loose[1] + Vector3(0.0, 0.0, loose[2]), BeyondForge.BLACK_STONE)
		stone.basis = Basis(Vector3.RIGHT, -PI * 0.5) * Basis(Vector3.UP, turn) * Basis(Vector3.BACK, loose[2])
	for side: float in [-1.0, 1.0]:
		var foot := _place(ARCH + Vector2(side * 3.7, 0.0))
		WorldKit.block(self, foot + Vector3.UP * 0.30, Vector3(2.7, 1.5, 2.3), BeyondForge.BLACK_STONE, 0.10, true)
		WorldKit.block(self, foot + Vector3(side * 0.2, 1.15, 0.0), Vector3(2.0, 0.5, 1.8), BeyondForge.PALE_STONE, 0.08, true)

func _small_arch(p: Vector2, yaw: float, radius: float) -> void:
	var at := _place(p, radius * 0.78)
	_ring(at, yaw, radius, radius + 0.62, 0.75, 18, [2, 3, 14] if radius > 2.1 else [15, 16, 5], 6)
	for i in 4:
		var rubble := _place(p + Vector2.from_angle(i * 2.1 + yaw) * _random.randf_range(1.2, 2.6), 0.12)
		var stone := WorldKit.block(self, rubble, Vector3(0.62, 0.42, 0.5) * _random.randf_range(0.6, 1.2), BeyondForge.BLACK_STONE, 0.07)
		stone.rotation = Vector3(_random.randf_range(-0.4, 0.4), _random.randf() * TAU, _random.randf_range(-0.4, 0.4))

func _pillar(degrees: float, tall: float, broken: bool) -> void:
	var turn := deg_to_rad(degrees)
	var p := Vector2(sin(turn), cos(turn)) * 9.5
	var foot := _place(p)
	foot.y = minf(foot.y, BeyondLayout.LIFT) - 0.15
	var root := Node3D.new()
	root.position = foot
	root.rotation.y = turn + PI
	add_child(root)
	var low := BeyondLayout.LIFT + 0.12 - foot.y
	WorldKit.block(root, Vector3(0.0, low * 0.5, 0.0), Vector3(1.5, low + 0.2, 1.5), BeyondForge.BLACK_STONE, 0.07)
	WorldKit.block(root, Vector3(0.0, low + 0.24, 0.0), Vector3(1.18, 0.30, 1.18), BeyondForge.PALE_STONE, 0.05)
	var y := low + 0.38
	var parts := 2 if broken else 3
	var part := (tall - 0.9) / 3.0
	for i in parts:
		var wide := lerpf(0.47, 0.38, i / 3.0)
		var drum := WorldKit.piece(root, WorldKit.round_mesh(wide, wide * 0.95, part * (0.7 if broken and i == 1 else 1.0), 8), Vector3(_random.randf_range(-0.02, 0.02), y + part * 0.5, 0.0), BeyondForge.BLACK_STONE.lightened(i * 0.03))
		drum.rotation.y = PI / 8.0
		y += part
	var signs := MeshInstance3D.new()
	signs.mesh = BeyondForge.sign_column(0.46, 2 if broken else (3 if tall < 4.0 else 5), int(absf(degrees)) % 12 + 4, 1.0)
	signs.material_override = _signs
	signs.position = Vector3(0.0, low + 0.5 + part * (0.85 if broken else 1.5), 0.452)
	signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(signs)
	if broken:
		var lost := WorldKit.piece(root, WorldKit.round_mesh(0.40, 0.38, part, 8), Vector3(1.1, low + 0.15, 0.5), BeyondForge.BLACK_STONE)
		lost.rotation = Vector3(0.2, 0.4, 1.35)
	else:
		WorldKit.block(root, Vector3(0.0, y + 0.10, 0.0), Vector3(1.02, 0.24, 1.02), BeyondForge.PALE_STONE, 0.05)
		WorldKit.block(root, Vector3(0.0, y + 0.30, 0.0), Vector3(0.76, 0.18, 0.76), BeyondForge.BLACK_STONE, 0.04)
		for corner in 4:
			var out := Vector3(0.40, 0.0, 0.40).rotated(Vector3.UP, corner * PI * 0.5)
			WorldKit.beam(root, out + Vector3.UP * (y + 0.2), out * 0.72 + Vector3.UP * (y + 0.78), 0.075, 0.075, BeyondForge.GOLD)
		sources.push_back(foot + Vector3.UP * (y + 0.95))
	var shape := CylinderShape3D.new()
	shape.radius = 0.62
	shape.height = y
	WorldKit.collider(root, shape, Vector3.UP * y * 0.5)

func _standing_stone(p: Vector2, yaw: float, tall: float, first: int) -> void:
	var root := Node3D.new()
	root.position = _place(p)
	root.rotation = Vector3(_random.randf_range(-0.05, 0.05), yaw, _random.randf_range(-0.07, 0.07))
	add_child(root)
	var wide := tall * 0.36
	WorldKit.piece(root, forge.standing_stone(tall, wide), Vector3.ZERO, BeyondForge.BLACK_STONE)
	var signs := MeshInstance3D.new()
	var size := wide * 0.62
	signs.mesh = BeyondForge.sign_column(size, 3, first, 1.0)
	signs.material_override = _signs
	signs.position = Vector3(0.0, tall * 0.50 - 0.1, wide * 0.29)
	signs.rotation.x = -0.05
	signs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(signs)
	var shape := BoxShape3D.new()
	shape.size = Vector3(wide * 0.95, tall, wide * 0.5)
	WorldKit.collider(root, shape, Vector3.UP * (tall * 0.5 - 0.3))

func _banner(p: Vector2, yaw: float, sign: int) -> void:
	var foot := _place(p)
	var frame := Transform3D(Basis(Vector3.UP, yaw), foot)
	WorldKit.block(self, foot + Vector3.UP * 0.10, Vector3(0.62, 0.42, 0.62), BeyondForge.BLACK_STONE, 0.06, true)
	WorldKit.beam(self, foot, frame * Vector3(0.0, 4.9, 0.0), 0.085, 0.085, BeyondForge.IRON)
	WorldKit.beam(self, frame * Vector3(-0.72, 4.45, 0.0), frame * Vector3(0.72, 4.45, 0.0), 0.06, 0.06, BeyondForge.IRON)
	var tip := WorldKit.piece(self, WorldKit.round_mesh(0.10, 0.0, 0.46, 6), frame * Vector3(0.0, 5.05, 0.0), BeyondForge.GOLD)
	tip.rotation.y = yaw
	for side: float in [-1.0, 1.0]:
		WorldKit.piece(self, WorldKit.round_mesh(0.05, 0.03, 0.13, 6), frame * Vector3(side * 0.74, 4.45, 0.0), BeyondForge.GOLD)
	var cloth := MeshInstance3D.new()
	cloth.name = "Banner"
	cloth.mesh = BeyondForge.banner(1.12, 3.3, sign, _cloth)
	cloth.transform = frame.translated_local(Vector3(0.0, 4.40, 0.10))
	cloth.extra_cull_margin = 0.5
	add_child(cloth)

func _lantern(p: Vector2, side: float) -> void:
	var foot := _place(p)
	var top := foot + Vector3.UP * 2.75
	var hang := top + Vector3(side * 0.62, -0.12, 0.0)
	WorldKit.block(self, foot + Vector3.UP * 0.05, Vector3(0.44, 0.34, 0.44), BeyondForge.BLACK_STONE, 0.05, true)
	WorldKit.beam(self, foot, top, 0.09, 0.09, BeyondForge.IRON)
	WorldKit.beam(self, top - Vector3.UP * 0.05, hang + Vector3.UP * 0.12, 0.06, 0.06, BeyondForge.IRON)
	WorldKit.beam(self, top - Vector3.UP * 0.62, top + Vector3(side * 0.40, -0.06, 0.0), 0.04, 0.04, BeyondForge.IRON)
	for i in 3:
		_links.push_back(Transform3D(Basis(Vector3.UP, i * PI * 0.5).scaled(Vector3.ONE * 0.7), hang + Vector3.DOWN * i * 0.095))
	var lamp := hang + Vector3.DOWN * 0.62
	WorldKit.piece(self, WorldKit.round_mesh(0.20, 0.03, 0.17, 6), lamp + Vector3.UP * 0.30, BeyondForge.IRON)
	WorldKit.piece(self, WorldKit.round_mesh(0.12, 0.15, 0.06, 6), lamp - Vector3.UP * 0.20, BeyondForge.IRON)
	WorldKit.piece(self, WorldKit.round_mesh(0.085, 0.095, 0.30, 8), lamp, Color("#ffcf90", Surfaces.LAMP))
	for i in 6:
		var out := Vector3(0.145, 0.0, 0.0).rotated(Vector3.UP, i * TAU / 6.0)
		WorldKit.beam(self, lamp + out - Vector3.UP * 0.20, lamp + out + Vector3.UP * 0.24, 0.018, 0.018, BeyondForge.IRON)
	Lamplight.hang(self, lamp, 1.35, 7.0, 0.42, AMBER).by_day = true

func _fire_bowl(p: Vector2) -> void:
	var foot := _place(p)
	WorldKit.block(self, foot + Vector3.UP * 0.08, Vector3(0.78, 0.42, 0.78), BeyondForge.BLACK_STONE, 0.06, true)
	WorldKit.piece(self, WorldKit.round_mesh(0.22, 0.15, 0.62, 8), foot + Vector3.UP * 0.58, BeyondForge.PALE_STONE)
	WorldKit.piece(self, WorldKit.round_mesh(0.18, 0.50, 0.30, 12), foot + Vector3.UP * 1.00, BeyondForge.IRON)
	WorldKit.piece(self, WorldKit.round_mesh(0.53, 0.50, 0.07, 12), foot + Vector3.UP * 1.17, BeyondForge.GOLD)
	_bowls.push_back(Transform3D(Basis.from_scale(Vector3.ONE * 0.86), foot + Vector3.UP * 1.10))
	var lamp := Lamplight.hang(self, foot + Vector3.UP * 1.75, 1.7, 8.0, 0.55, VIOLET)
	lamp.by_day = true
	magic_lamps.push_back(lamp)

func _candles() -> void:
	var groups := [Vector2(-1.9, 6.3), Vector2(1.95, 6.2), Vector2(-5.6, 2.9), Vector2(5.5, 3.1), Vector2(-5.9, -2.2), Vector2(5.8, -2.4), Vector2(-2.6, -5.6), Vector2(2.7, -5.5),
		Vector2(-3.4, 15.6), Vector2(3.6, 15.4), Vector2(-3.0, -9.3), Vector2(3.1, -9.2)]
	for i in groups.size():
		var group: Vector2 = groups[i]
		for k in 5:
			var p := group + Vector2.from_angle(k * 2.4 + i) * (0.05 + 0.085 * k)
			var tall := _random.randf_range(0.10, 0.34)
			var wide := _random.randf_range(0.032, 0.055)
			var away := p.length()
			var y := BeyondLayout.floor_at(p)
			if away > BeyondLayout.PLATFORM and away < BeyondLayout.PLATFORM_FOOT:
				# On the tread, not on the slope the feet use.
				var step := floorf((BeyondLayout.PLATFORM_FOOT - away) / (BeyondLayout.PLATFORM_FOOT - BeyondLayout.PLATFORM) * STEPS)
				y = BeyondLayout.LIFT + 0.05 + (step + 0.5) * (BeyondLayout.PLATFORM_TOP - BeyondLayout.LIFT - 0.05) / STEPS
			var foot := Vector3(BeyondLayout.CENTER.x + p.x, y, BeyondLayout.CENTER.y + p.y)
			var wax := WorldKit.piece(self, WorldKit.round_mesh(wide * 1.12, wide, tall, 8), foot + Vector3.UP * tall * 0.5, Color("#d9c7b4", Surfaces.PLASTER))
			wax.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_flames.push_back(Transform3D(Basis.from_scale(Vector3.ONE * wide * 2.3), foot + Vector3.UP * (tall - 0.004)))
		if i in [0, 1, 6]:
			var at := Vector3(BeyondLayout.CENTER.x + group.x, BeyondLayout.floor_at(group) + 0.45, BeyondLayout.CENTER.y + group.y)
			Lamplight.hang(self, at, 1.1, 4.0, 0.30, AMBER).by_day = true

func _chains() -> void:
	var arch := _place(ARCH)
	arch.y = ARCH_HEIGHT
	var ends := []
	for source in sources:
		ends.push_back(source - Vector3.UP * 0.55)
	_chain(arch + Vector3(-4.0, 3.9, 0.7), ends[ends.size() - 2] if ends.size() > 4 else ends[0], 1.4)
	_chain(arch + Vector3(5.2, 1.6, 0.7), ends[ends.size() - 1], 1.2)
	_chain(arch + Vector3(-2.2, 4.5, 0.65), arch + Vector3(-2.3, 1.6, 0.7), 0.0)
	_chain(arch + Vector3(0.6, 4.9, 0.65), arch + Vector3(0.6, 3.1, 0.7), 0.0)
	_chain(ends[0], ends[2], 0.9)
	_chain(ends[1], ends[1] + Vector3.DOWN * 1.7, 0.0)

func _chain(a: Vector3, b: Vector3, slack: float) -> void:
	var count := ceili((a.distance_to(b) + slack * slack * 0.8) / 0.155)
	for i in count:
		var part := (i + 0.5) / count
		var at := a.lerp(b, part) - Vector3.UP * sin(part * PI) * slack
		var next := a.lerp(b, part + 0.02) - Vector3.UP * sin((part + 0.02) * PI) * slack
		var way := (next - at).normalized()
		var side := way.cross(Vector3.BACK if absf(way.z) < 0.9 else Vector3.RIGHT).normalized()
		_links.push_back(Transform3D(Basis(side, way, side.cross(way)).rotated(way, i * PI * 0.5), at))

func _batch(mesh: Mesh, frames: Array[Transform3D], title: String) -> MultiMeshInstance3D:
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
	add_child(display)
	return display

func _fires(frames: Array[Transform3D], strange: float, title: String) -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_color(Color(strange, 0.0, 0.0))
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
		surface.set_uv(corner)
		surface.add_vertex(Vector3(corner.x - 0.5, 1.0 - corner.y, 0.0))
	var finish := ShaderMaterial.new()
	finish.shader = FLAME
	surface.set_material(finish)
	_batch(surface.commit(), frames, title).extra_cull_margin = 1.0
