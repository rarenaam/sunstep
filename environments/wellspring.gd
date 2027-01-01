class_name Wellspring
extends Node3D
## An island that lives off a well of Essence. The Hollow want to drink it dry.
## Five old stones stand around the well, each with a climb of its own.

const WELL := ValleyGround.WELL
const RIFT := Vector2(151.0, 46.4)
const ARRIVAL := Vector2(144.4, 42.8)
const BASIN := 2.15
const TERRACE := 4.6
const DECK := 0.50
const PALE := [Color("#c6c1b3", Surfaces.STONE), Color("#b4b0a5", Surfaces.STONE), Color("#d2ccbc", Surfaces.STONE), Color("#a9a69c", Surfaces.STONE)]
const MOSS := Color("#7f9a58", Surfaces.MOSS)
const LIVING := Color(0.62, 1.10, 1.32)
const DULL := Color("#4b4260")
## Direction seen from the well in degrees, distance from it, and the height of
## the top above the ground. The last one hangs in the air beyond the edge.
const PERCHES := [[50.0, 14.0, 2.95], [128.0, 15.0, 3.85], [262.0, 15.5, 3.30], [312.0, 14.5, 4.10], [194.6, 0.0, 1.35]]
const BEYOND := 10.6

static var _isle: SkyIsle

var land := EssenceLand.new(WELL)
var crystals: Array[NullCrystal] = []
var target: InteractionTarget
## How much Essence the well holds, from 0 to 1.
var life := 1.0
var _shown := -1.0
var _surge := 0.0
var _clock := 0.0
var _heart := MeshInstance3D.new()
var _heart_light := StandardMaterial3D.new()
var _light: Lamplight
var _water := ShaderMaterial.new()
var _beam := ShaderMaterial.new()
var _gauge: Array[StandardMaterial3D] = []
var _debris := Surfaces.finish(preload("res://shaders/debris.gdshader"))
var _thorns := MultiMesh.new()
var _thorn_places: Array[Transform3D] = []
var _random := RandomNumberGenerator.new()

func build() -> void:
	_random.seed = 7741
	_basin()
	for i in PERCHES.size():
		_perch(i)
		var crystal := NullCrystal.new()
		crystal.position = perch(i)
		crystal.rotation.y = i * 1.3
		add_child(crystal)
		crystals.append(crystal)
	WorldKit.bake_blocks(self, land.stone)
	_heart_of_the_well()
	_loose_rock()
	_grow_thorns()

static func isle() -> SkyIsle:
	if _isle == null:
		_isle = ValleyGround.find_isle("wellspring")
	return _isle

## Middle of the top of a stone.
static func perch(index: int) -> Vector3:
	return _frame(index) * (Vector3(BEYOND if PERCHES[index][1] == 0.0 else 0.0, PERCHES[index][2], 0.0))

## The ground below a stone. X points away from the well, Z runs clockwise
## around it as seen from above.
static func _frame(index: int) -> Transform3D:
	var angle := deg_to_rad(PERCHES[index][0])
	var away: float = PERCHES[index][1]
	var spot := WELL + Vector2.from_angle(angle) * away
	if away == 0.0:
		spot = isle().edge_point(angle, 0.7)
	return Transform3D(Basis(Vector3.UP, -angle), ExpansionLayout.ground(spot))

## Height of the ground and the terrace around the well.
static func floor_at(point: Vector2) -> float:
	var away := point.distance_to(WELL)
	var level := ValleyGround.height_on(isle(), point.x, point.y)
	if away < TERRACE:
		var deck := ValleyGround.height_on(isle(), WELL.x, WELL.y) + DECK * clampf((TERRACE - away) / (TERRACE - 3.0), 0.0, 1.0)
		level = maxf(level, deck)
	return level

## Trees and rocks stay out of the climbs and out of the way to the well.
static func keeps_clear(point: Vector2) -> bool:
	var away := point.distance_to(WELL)
	if away > 60.0:
		return false
	if away < 9.0 or point.distance_to(RIFT) < 5.0 or point.distance_to(ARRIVAL) < 5.0:
		return true
	for i in PERCHES.size():
		var stone := perch(i)
		var spot := Vector2(stone.x, stone.z)
		if Geometry2D.get_closest_point_to_segment(point, spot, WELL).distance_to(point) < 2.7:
			return true
		var around := Vector2.from_angle(deg_to_rad(PERCHES[i][0])).orthogonal() * 8.5
		if Geometry2D.get_closest_point_to_segment(point, spot - around, spot + around).distance_to(point) < 3.2:
			return true
	return false

## A burst of light, such as when the well wakes up.
func surge(strength := 1.0) -> void:
	_surge = maxf(_surge, strength)

func _process(delta: float) -> void:
	_clock += delta
	_surge = move_toward(_surge, 0.0, delta * 0.8)
	_heart.rotation.y += delta * (0.5 + _surge * 5.0)
	_heart.position.y = _heart_height() + sin(_clock * 1.6) * 0.10
	if absf(life - _shown) > 0.0015 or _surge > 0.0:
		_show_life()

func _show_life() -> void:
	_shown = life
	var reach := isle().reach
	var radius := lerpf(0.5, reach + 5.0, life)
	var shifted := absf(radius - land.living) > 0.03
	if shifted:
		land.spread(radius)
		_debris.set_shader_parameter("living", radius)
		_debris.set_shader_parameter("drift", 1.0 - life)
		for i in _thorn_places.size():
			var place := _thorn_places[i]
			var gap := Vector2(place.origin.x, place.origin.z).distance_to(WELL) - radius
			var size := smoothstep(-0.6, 3.2, gap)
			_thorns.set_instance_transform(i, place.scaled_local(Vector3.ONE * maxf(size, 0.001)))
	for finish in [_water, _beam]:
		finish.set_shader_parameter("life", life)
		finish.set_shader_parameter("surge", _surge)
	var strength := clampf(life * 1.25 + _surge * 0.5, 0.0, 1.0)
	_heart_light.albedo_color = DULL.lerp(LIVING, strength).lerp(Color.WHITE, _surge * 0.6)
	_heart.scale = Vector3.ONE * (0.55 + life * 0.45 + _surge * 0.25)
	_light.strength = 0.25 + 2.95 * life + 4.0 * _surge
	_light.burn(1.0)
	for i in _gauge.size():
		_gauge[i].albedo_color = DULL.lerp(LIVING, clampf(life * 4.0 - i, 0.0, 1.0))

func _heart_height() -> float:
	return ValleyGround.height_on(isle(), WELL.x, WELL.y) + 2.85

# --- The well ---

func _basin() -> void:
	var center := ExpansionLayout.ground(WELL)
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Paving slopes up from the grass, so nobody trips on the way in.
	var profile := [Vector2(TERRACE, -0.12), Vector2(3.9, 0.16), Vector2(3.05, DECK - 0.02), Vector2(2.72, DECK), Vector2(BASIN, DECK), Vector2(BASIN, 0.20)]
	const SLABS := 30
	for ring in profile.size() - 1:
		for i in SLABS:
			var shift := 0.5 * (ring % 2)
			var from := (i + shift) * TAU / SLABS
			var to := (i + 1 + shift) * TAU / SLABS
			var tint := (PALE[_random.randi() % PALE.size()] as Color).darkened(_random.randf() * 0.10)
			if ring == 0 and _random.randf() < 0.4:
				tint = MOSS
			_paver(surface, profile[ring], profile[ring + 1], from, to, tint)
	surface.generate_normals()
	surface.set_material(land.stone)
	var display := MeshInstance3D.new()
	display.name = "Terrace"
	display.mesh = surface.commit()
	display.position = center
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)
	var hull := ConvexPolygonShape3D.new()
	var corners := PackedVector3Array()
	for i in 24:
		var out := Vector3(cos(i * TAU / 24.0), 0.0, sin(i * TAU / 24.0))
		corners.append(out * TERRACE + Vector3.DOWN * 0.12)
		corners.append(out * 2.95 + Vector3.UP * DECK)
	hull.points = corners
	WorldKit.collider(self, hull, center)

	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE * (BASIN + 0.05) * 2.0
	sheet.orientation = PlaneMesh.FACE_Y
	_water.shader = preload("res://shaders/well_water.gdshader")
	sheet.material = _water
	var pool := MeshInstance3D.new()
	pool.mesh = sheet
	pool.position = center + Vector3.UP * (DECK - 0.05)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)

	# Four posts, like the four points of a mark. Together they show how much
	# Essence the well has left.
	for i in 4:
		var out := Vector3(cos(i * PI * 0.5 + 0.12), 0.0, sin(i * PI * 0.5 + 0.12))
		var foot := center + out * 5.5
		foot.y = floor_at(Vector2(foot.x, foot.z))
		WorldKit.block(self, foot + Vector3.UP * 0.50, Vector3(0.50, 1.24, 0.50), PALE[i], 0.08, true).rotation.y = -i * PI * 0.5
		WorldKit.block(self, foot + Vector3.UP * 0.10, Vector3(0.74, 0.40, 0.74), PALE[3], 0.08).rotation.y = -i * PI * 0.5
		var light := StandardMaterial3D.new()
		light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		light.vertex_color_use_as_albedo = true
		var gem := _gem(Vector3(0.15, 0.66, 0.15), light)
		gem.position = foot + Vector3.UP * 1.36
		add_child(gem)
		_gauge.append(light)

	target = preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	target.title = "The well"
	target.speaker = "Wellspring"
	target.accent = MarkEmblem.LINE
	target.reach = 5.0
	target.position = center + Vector3.UP * 1.1
	add_child(target)

## One slab, with a dark joint around it.
func _paver(surface: SurfaceTool, low: Vector2, high: Vector2, from: float, to: float, tint: Color) -> void:
	const JOINT := 0.045
	var middle := (from + to) * 0.5
	var out := Vector3(cos(middle), 0.0, sin(middle))
	var along := Vector3(-out.z, 0.0, out.x)
	var shift := Vector2(_random.randf(), _random.randf()) * 4.0
	var rings := []
	for inset: float in [0.0, JOINT]:
		var a := low.lerp(high, inset / low.distance_to(high))
		var b := high.lerp(low, inset / low.distance_to(high))
		var ring := []
		for corner: Array in [[a, from, 1.0], [a, to, -1.0], [b, to, -1.0], [b, from, 1.0]]:
			var place: Vector2 = corner[0]
			var turn: float = corner[1] + corner[2] * inset / place.x
			ring.append(Vector3(cos(turn) * place.x, place.y, sin(turn) * place.x))
		rings.append(ring)
	var joint := Color(tint.darkened(0.55), tint.a)
	surface.set_smooth_group(-1)
	surface.set_uv2(Vector2.ZERO)
	var faces := [[rings[1][0], rings[1][1], rings[1][2], rings[1][3], tint, tint]]
	for i in 4:
		var next := (i + 1) % 4
		faces.append([rings[0][i], rings[0][next], rings[1][next], rings[1][i], joint, tint])
	for face: Array in faces:
		for k: int in [0, 1, 2, 0, 2, 3]:
			var corner: Vector3 = face[k]
			surface.set_color(face[4] if k < 2 else face[5])
			surface.set_uv(Vector2(corner.dot(along), corner.dot(out)) + shift)
			surface.add_vertex(corner)

func _heart_of_the_well() -> void:
	_heart_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_heart_light.vertex_color_use_as_albedo = true
	var gem := _gem(Vector3(0.42, 1.55, 0.42), _heart_light)
	_heart.mesh = gem.mesh
	_heart.material_override = _heart_light
	_heart.position = Vector3(WELL.x, _heart_height(), WELL.y)
	gem.free()
	add_child(_heart)
	_light = Lamplight.hang(self, _heart.position, 3.2, 15.0, 1.1, Color("#4fb8ff"))
	_light.by_day = true
	_beam.shader = preload("res://shaders/essence_beam.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(3.4, 46.0)
	sheet.center_offset = Vector3(0.0, 23.0, 0.0)
	sheet.material = _beam
	var beam := MeshInstance3D.new()
	beam.mesh = sheet
	beam.position = Vector3(WELL.x, _heart_height() - 2.4, WELL.y)
	beam.extra_cull_margin = 2.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)

## A cut stone whose faces differ a little in brightness.
func _gem(size: Vector3, finish: Material) -> MeshInstance3D:
	var surface := HollowForge.begin()
	for i in 6:
		var a := Vector3(cos(i * TAU / 6.0) * size.x, 0, sin(i * TAU / 6.0) * size.z)
		var b := Vector3(cos((i + 1) * TAU / 6.0) * size.x, 0, sin((i + 1) * TAU / 6.0) * size.z)
		for half: int in [0, 1]:
			var tip := Vector3(0, size.y * (0.66 if half == 0 else -0.40), 0)
			var tone := Color.WHITE.darkened([0.0, 0.16, 0.06, 0.24, 0.10, 0.20][(i + half * 2) % 6])
			for corner: Vector3 in ([tip, a, b] if half == 0 else [tip, b, a]):
				surface.set_color(tone)
				surface.set_normal(Vector3.UP)
				surface.add_vertex(corner)
	var gem := MeshInstance3D.new()
	gem.mesh = surface.commit()
	gem.material_override = finish
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gem

# --- The five stones ---

func _perch(index: int) -> void:
	var root := Node3D.new()
	root.name = "Stone_%d" % index
	root.transform = _frame(index)
	add_child(root)
	var top: float = PERCHES[index][2]
	match index:
		0:
			# Three steps, one jump each.
			_stack(root, Vector3(0, top, 0), Vector2(2.7, 2.7))
			_stack(root, Vector3(0.2, 1.95, -3.05), Vector2(1.7, 1.7), 0.10)
			_stack(root, Vector3(-0.1, 0.95, -5.60), Vector2(1.8, 1.8), -0.12)
		1:
			# Two ledges to pull yourself up on.
			_stack(root, Vector3(0, 2.0, 1.0), Vector2(3.0, 5.0))
			_stack(root, Vector3(0, top, 0), Vector2(2.7, 2.7))
		2:
			# A column that fell against its neighbor, and broke.
			_stack(root, Vector3(0, top, 0), Vector2(2.7, 2.6))
			_ramp(root, Vector3(0.1, -0.12, -9.6), Vector3(0.0, 1.55, -5.7))
			_ramp(root, Vector3(0.0, 2.05, -4.35), Vector3(0.0, top, -1.28))
			_stack(root, Vector3(0.0, 1.72, -4.7), Vector2(0.9, 0.7))
		3:
			# Half an arch. The highest of the five.
			_stack(root, Vector3(0, top, 0), Vector2(2.6, 2.6))
			_stack(root, Vector3(0.1, 3.0, 3.75), Vector2(1.6, 1.6), 0.08)
			_stack(root, Vector3(-0.1, 1.85, 6.5), Vector2(1.9, 1.9), -0.10)
			for i in 4:
				var turn := i * 0.27
				var stone := WorldKit.block(root, Vector3(0.0, top - 0.62 + sin(turn) * 1.75, -3.05 + cos(turn) * 1.75), Vector3(0.80, 0.52, 0.62), _tone(), 0.06, true)
				stone.rotation.x = turn
		4:
			# Pieces that already came loose.
			_drifter(root, Vector3(2.7, 0.35, 0.2), Vector2(2.0, 2.0), 0.16)
			_drifter(root, Vector3(6.5, 0.85, -0.3), Vector2(1.8, 1.8), -0.10)
			_drifter(root, Vector3(BEYOND, top, 0.0), Vector2(3.1, 3.1), 0.05)

## A square pillar. One plain shape carries the runner, as wide as the capital,
## so there is no rim to get stuck under.
func _stack(root: Node3D, top: Vector3, footprint: Vector2, yaw := 0.0) -> void:
	WorldKit.block(root, top + Vector3.DOWN * 0.16, Vector3(footprint.x, 0.32, footprint.y), PALE[2], 0.07).rotation.y = yaw
	var level := top.y - 0.32
	while level > -0.5:
		var height := _random.randf_range(0.56, 0.74)
		var shrink := _random.randf_range(0.06, 0.15)
		WorldKit.block(root, Vector3(top.x, level - height * 0.5, top.z), Vector3(footprint.x - shrink, height, footprint.y - shrink), _tone(), 0.07).rotation.y = yaw
		level -= height
	var shape := BoxShape3D.new()
	shape.size = Vector3(footprint.x, top.y + 0.8, footprint.y)
	WorldKit.collider(root, shape, top + Vector3.DOWN * shape.size.y * 0.5).rotation.y = yaw
	var side := Basis(Vector3.UP, yaw) * Vector3(footprint.x * 0.27, 0.0, footprint.y * -0.24)
	WorldKit.moss(root, top + side, Vector2(footprint.x * 0.56, footprint.y * 0.50)).rotation.y = yaw + 0.2

## A straight piece of column. Its upper side runs from one point to the other.
func _ramp(root: Node3D, from: Vector3, to: Vector3) -> void:
	var piece := WorldKit.block(root, Vector3.ZERO, Vector3(1.15, 0.70, from.distance_to(to)), _tone(), 0.10, true)
	piece.basis = Basis.looking_at(to - from)
	piece.position = (from + to) * 0.5 - piece.basis.y * 0.35

## A loose piece of the island that still hangs in the air.
func _drifter(root: Node3D, top: Vector3, footprint: Vector2, yaw: float) -> void:
	WorldKit.block(root, top + Vector3.DOWN * 0.28, Vector3(footprint.x, 0.56, footprint.y), _tone(), 0.09, true).rotation.y = yaw
	WorldKit.moss(root, top + Vector3(-0.2, 0.0, 0.2), Vector2(footprint.x * 0.76, footprint.y * 0.70)).rotation.y = yaw + 0.3
	for i in 5:
		var spot := Vector3((i % 2 - 0.5) * footprint.x * 0.45, -0.72 - (i / 2) * 0.42, ((i / 2) % 2 - 0.5) * footprint.y * 0.36)
		var rubble := WorldKit.block(root, top + spot, Vector3(footprint.x * (0.58 - i * 0.07), 0.66, footprint.y * (0.54 - i * 0.06)), Color("#837b8a", Surfaces.STONE).lightened(0.04 * i), 0.10)
		rubble.rotation = Vector3(i * 0.4, i * 1.1, i * 0.3)

# --- What the Hollow do to it ---

func _loose_rock() -> void:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rough := FastNoiseLite.new()
	rough.seed = 5
	rough.frequency = 0.55
	const TURNS := 9
	const ROWS := 5
	var corner := func(row: int, column: int) -> Vector3:
		var tilt := PI * row / ROWS
		var turn := TAU * (column % TURNS) / TURNS
		var unit := Vector3(sin(tilt) * cos(turn), cos(tilt), sin(tilt) * sin(turn))
		return unit * (1.0 + rough.get_noise_3dv(unit * 2.4) * 0.8) * Vector3(1.0, 0.62 if unit.y > 0.0 else 1.15, 0.9)
	for row in ROWS:
		for column in TURNS:
			for point: Vector2i in [Vector2i(row, column), Vector2i(row, column + 1), Vector2i(row + 1, column), Vector2i(row, column + 1), Vector2i(row + 1, column + 1), Vector2i(row + 1, column)]:
				surface.set_smooth_group(-1)
				surface.set_color((Color("#7fa556") if point.x < 2 else Color("#8a7f92")).srgb_to_linear())
				surface.add_vertex(corner.call(point.x, point.y))
	surface.generate_normals()
	_debris.set_shader_parameter("well", WELL)
	surface.set_material(_debris)
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = surface.commit()
	batch.instance_count = 22
	var island := isle()
	for i in batch.instance_count:
		var angle := i * TAU / batch.instance_count + _random.randf_range(-0.10, 0.10)
		var edge := island.edge_point(angle, -_random.randf_range(1.6, 5.5))
		var size := _random.randf_range(0.35, 1.25)
		var frame := Basis.from_euler(Vector3(_random.randf_range(-0.3, 0.3), _random.randf() * TAU, _random.randf_range(-0.3, 0.3))).scaled(Vector3.ONE * size)
		batch.set_instance_transform(i, Transform3D(frame, Vector3(edge.x, island.lift + _random.randf_range(-3.2, 1.6), edge.y)))
	var display := MultiMeshInstance3D.new()
	display.name = "Loose rock"
	display.multimesh = batch
	display.extra_cull_margin = 6.0
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)

## Dark splinters push up wherever the land has gone ashen.
func _grow_thorns() -> void:
	var surface := HollowForge.begin()
	for i in 4:
		var turn := i * 1.7
		var out := Vector3(cos(turn), 0, sin(turn))
		HollowForge.splinter(surface, Transform3D(Basis(out.cross(Vector3.UP).normalized(), -0.16 - i * 0.13), out * 0.14 * i),
			Vector3(0.12, 1.25 - i * 0.24, 0.10), HollowForge.PLATE.lerp(HollowForge.EDGE, i * 0.2))
	var finish := HollowForge.finish(1.0, 0.6)
	finish.set_shader_parameter("heat", 0.55)
	surface.set_material(finish)
	_thorns.transform_format = MultiMesh.TRANSFORM_3D
	_thorns.mesh = surface.commit()
	var island := isle()
	for i in 400:
		if _thorn_places.size() >= 42:
			break
		var point := island.center + Vector2.from_angle(_random.randf() * TAU) * sqrt(_random.randf()) * island.reach
		if island.margin(point) < 1.0 or keeps_clear(point) or ValleyGround.trail_distance(point) < 1.8:
			continue
		var size := _random.randf_range(0.55, 1.5)
		_thorn_places.append(Transform3D(Basis(Vector3.UP, _random.randf() * TAU).scaled(Vector3.ONE * size), ExpansionLayout.ground(point, -0.05)))
	_thorns.instance_count = _thorn_places.size()
	var display := MultiMeshInstance3D.new()
	display.name = "Thorns"
	display.multimesh = _thorns
	display.custom_aabb = AABB(Vector3(WELL.x - 34, 0, WELL.y - 34), Vector3(68, 12, 68))
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(display)

func _tone() -> Color:
	return PALE[_random.randi() % PALE.size()]
