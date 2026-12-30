class_name Homecoming
extends Node3D
## The pieces of the broken world that the runner brought home. They hang in the
## sky around Willow Run, too far away to walk on, each in the colors of the
## land it was. A new one comes gliding in when the runner is back.

signal came_home(land: String, way: String)

## Middle, height and radius of every place in the sky, in the order in which
## they fill up. All of them keep clear of the islands.
const PLACES := [
	Vector4(4, 137, 26, 9.7), Vector4(186, -30, 30, 11.1), Vector4(-121, -51, 24, 10.0), Vector4(69, -168, 40, 10.2),
	Vector4(-52, 152, 30, 8.8), Vector4(167, -75, 24, 8.1), Vector4(-20, -183, 38, 7.4), Vector4(101, 156, 28, 7.8),
	Vector4(-63, -123, 50, 9.4), Vector4(136, -120, 30, 7.0), Vector4(-195, 76, 50, 7.6), Vector4(46, 194, 51, 10.1),
	Vector4(-159, -93, 32, 8.7), Vector4(152, 128, 18, 7.4), Vector4(-56, 198, 44, 9.2), Vector4(-204, 14, 16, 11.7),
	Vector4(2, 184, 60, 9.5), Vector4(-82, -177, 14, 7.6)
]
const COLORS := {
	"meadow": [Color("#8fb24a", Surfaces.MOSS), Color("#6f9a3f", Surfaces.CANOPY)],
	"autumn": [Color("#c59a45", Surfaces.MOSS), Color("#d07c2c", Surfaces.CANOPY)],
	"pines": [Color("#6c9158", Surfaces.MOSS), Color("#3f6f52", Surfaces.CANOPY)],
	"blossom": [Color("#9db55a", Surfaces.MOSS), Color("#e79db4", Surfaces.CANOPY)],
	"dusk": [Color("#7f86a8", Surfaces.MOSS), Color("#8a6fae", Surfaces.CANOPY)]
}
const ROCK := Color("#8f7f80", Surfaces.STONE)
const DEEP := Color("#6f7391", Surfaces.STONE)
const TRUNK := Color("#6b4b38", Surfaces.BARK)
const GLIDE := 15.0
const FROM := 120.0

## Somebody only wants to see a piece arrive. The sky goes back to what the
## story says afterwards.
var showing := false
## Tells whether somebody could see a piece arrive right now.
var watched := func() -> bool: return true
var _chronicle: Chronicle
var _shown: Array[String] = []
var _islets: Array[Node3D] = []
## Seconds that an islet has been on its way, by its number.
var _coming := {}
var _clock := 0.0
var _wait := 0.0

func setup(chronicle: Chronicle) -> void:
	name = "Homecoming"
	_chronicle = chronicle
	_settle()

## Another save counts from now on.
func start_over() -> void:
	showing = false
	_settle()

## Everything in its place at once.
func _settle() -> void:
	for islet in _islets:
		if is_instance_valid(islet):
			islet.free()
	_islets.clear()
	_coming.clear()
	_shown.assign(_chronicle.pieces)
	for i in _shown.size():
		_islets.append(_build(i, _shown[i]))

func count() -> int:
	return _islets.size()

## A piece of this land comes gliding in once more. Gives its place.
func show_again(land: String) -> Vector4:
	_settle()
	showing = true
	if _shown.size() == PLACES.size():
		_shown[-1] = land
		_islets[-1].free()
		_islets[-1] = _build(_shown.size() - 1, land)
	else:
		_shown.append(land)
		_islets.append(_build(_shown.size() - 1, land))
	_coming[_shown.size() - 1] = 0.0
	return PLACES[_shown.size() - 1]

## Where the newest piece is now.
func newest() -> Vector3:
	return _islets[-1].global_position if not _islets.is_empty() else Vector3.ZERO

func let_go() -> void:
	if showing:
		showing = false
		_settle()

func _process(delta: float) -> void:
	if _chronicle == null:
		return
	_clock += delta
	if not showing and _shown != _chronicle.pieces:
		if _chronicle.pieces.size() < _shown.size():
			_settle()
		elif watched.call():
			_wait += delta
			if _wait > 1.6:
				_wait = 0.0
				_welcome()
	for i in _islets.size():
		var spot: Vector4 = PLACES[i]
		var at := Vector3(spot.x, spot.z + sin(_clock * 0.21 + i * 1.7) * 0.7, spot.y)
		if _coming.has(i):
			_coming[i] += delta / GLIDE
			if _coming[i] >= 1.0:
				_coming.erase(i)
			else:
				var left := pow(1.0 - float(_coming[i]), 3.0)
				at += Vector3(spot.x, 0.0, spot.y).normalized() * FROM * left + Vector3.UP * 26.0 * left
		_islets[i].position = at

func _welcome() -> void:
	if _shown.size() == PLACES.size() or _chronicle.pieces.size() - _shown.size() > 1:
		# The sky is full, or several came at once: only the last one makes an entrance.
		var last := _chronicle.pieces.size() - 1
		_settle()
		_coming[last] = 0.0
	else:
		var land := _chronicle.pieces[_shown.size()]
		_shown.append(land)
		_islets.append(_build(_shown.size() - 1, land))
		_coming[_shown.size() - 1] = 0.0
	var spot: Vector4 = PLACES[_shown.size() - 1]
	came_home.emit(_shown[-1], way_of(Vector2(spot.x, spot.y)))

static func way_of(point: Vector2) -> String:
	var turn := roundi(point.angle() / (PI * 0.5))
	return ["east", "south", "west", "north"][posmod(turn, 4)]

# --- Building ---

func _build(number: int, land: String) -> Node3D:
	var spot: Vector4 = PLACES[number]
	var islet := Node3D.new()
	islet.name = "Piece_%d" % number
	islet.position = Vector3(spot.x, spot.z, spot.y)
	islet.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(islet)
	var random := RandomNumberGenerator.new()
	random.seed = 700 + number
	var radius := spot.w
	var tall := radius * random.randf_range(0.9, 1.3)
	var rims := [PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array(), PackedVector3Array()]
	const SIDES := 15
	var wobble := random.randf() * TAU
	for i in SIDES:
		var turn := i * TAU / SIDES
		var out := Vector3(cos(turn), 0.0, sin(turn)) * radius * (0.86 + 0.16 * sin(turn * 3.0 + wobble) + random.randf_range(-0.05, 0.05))
		rims[0].append(out * 0.55 + Vector3.UP * radius * random.randf_range(0.10, 0.15))
		rims[1].append(out)
		rims[2].append(out * 0.95 + Vector3.DOWN * tall * random.randf_range(0.10, 0.20))
		rims[3].append(out * random.randf_range(0.52, 0.72) + Vector3.DOWN * tall * random.randf_range(0.42, 0.60))
		rims[4].append(out * random.randf_range(0.14, 0.30) + Vector3.DOWN * tall * random.randf_range(0.78, 0.98))
	var top := PackedVector3Array()
	var crown := Vector3.UP * radius * 0.17
	var tip := Vector3(random.randf_range(-0.1, 0.1) * radius, -tall * 1.12, random.randf_range(-0.1, 0.1) * radius)
	var rock := PackedVector3Array()
	var deep := PackedVector3Array()
	for i in SIDES:
		var k := (i + 1) % SIDES
		top.append_array([crown, rims[0][i], rims[0][k]])
		_strip(top, rims[0], rims[1], i, k)
		_strip(rock, rims[1], rims[2], i, k)
		_strip(rock, rims[2], rims[3], i, k)
		_strip(deep, rims[3], rims[4], i, k)
		deep.append_array([rims[4][k], rims[4][i], tip])
	var tints: Array = COLORS[land]
	WorldKit.piece(islet, WorldKit.faceted_mesh(top), Vector3.ZERO, tints[0])
	WorldKit.piece(islet, WorldKit.faceted_mesh(rock), Vector3.ZERO, ROCK)
	WorldKit.piece(islet, WorldKit.faceted_mesh(deep), Vector3.ZERO, DEEP)
	for i in random.randi_range(3, 5):
		var turn := (i + random.randf_range(0.1, 0.7)) * TAU / 5.0
		var foot := Vector3(cos(turn), 0.0, sin(turn)) * radius * random.randf_range(0.34, 0.62) + Vector3.UP * radius * 0.09
		_tree(islet, foot, random.randf_range(0.8, 1.25) * radius * 0.42, land == "pines", tints[1], random)
	for part: GeometryInstance3D in islet.find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Nothing grows out there, so the grass does not have to know about it.
	var known := WorldKit.footprints.size()
	WorldKit.bake_blocks(islet, Surfaces.loose(islet.position), 1000.0)
	WorldKit.footprints.resize(known)
	# The anchor still burns.
	var light := MeshInstance3D.new()
	light.mesh = DriftMasonry.gem(Vector3(0.55, 1.7, 0.55))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.55, 1.25, 1.9)
	light.material_override = glow
	light.position = crown + Vector3.UP * 2.0
	light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	islet.add_child(light)
	return islet

func _strip(into: PackedVector3Array, upper: PackedVector3Array, lower: PackedVector3Array, i: int, k: int) -> void:
	into.append_array([upper[k], upper[i], lower[i], upper[k], lower[i], lower[k]])

func _tree(islet: Node3D, foot: Vector3, tall: float, pine: bool, tint: Color, random: RandomNumberGenerator) -> void:
	WorldKit.piece(islet, WorldKit.round_mesh(tall * 0.07, tall * 0.045, tall * 0.6, 6), foot + Vector3.UP * tall * 0.25, TRUNK)
	if pine:
		for i in 3:
			WorldKit.piece(islet, WorldKit.round_mesh(tall * (0.36 - i * 0.09), 0.02, tall * 0.5, 7), foot + Vector3.UP * tall * (0.52 + i * 0.26), tint.darkened(0.06 * (2 - i)))
		return
	for i in 3:
		var size := tall * random.randf_range(0.26, 0.40)
		var at := foot + Vector3(random.randf_range(-0.2, 0.2), 0.62 + i * 0.14, random.randf_range(-0.2, 0.2)) * tall
		WorldKit.piece(islet, _blob(size, random), at, tint.lightened(0.07 * i))

## A crown of leaves, seen from far away.
func _blob(size: float, random: RandomNumberGenerator) -> ArrayMesh:
	var rings: Array[PackedVector3Array] = []
	for row in 3:
		var ring := PackedVector3Array()
		var lean := (row - 1) * 0.85
		for i in 7:
			var turn := (i + 0.5 * (row % 2)) * TAU / 7.0
			ring.append(Vector3(cos(turn) * cos(lean), -sin(lean) * 0.86, sin(turn) * cos(lean)) * size * random.randf_range(0.90, 1.10))
		rings.append(ring)
	var corners := PackedVector3Array()
	for i in 7:
		var k := (i + 1) % 7
		corners.append_array([Vector3.UP * size * 0.95, rings[0][i], rings[0][k]])
		_strip(corners, rings[0], rings[1], i, k)
		_strip(corners, rings[1], rings[2], i, k)
		corners.append_array([rings[2][k], rings[2][i], Vector3.DOWN * size * 0.8])
	return WorldKit.faceted_mesh(corners)
