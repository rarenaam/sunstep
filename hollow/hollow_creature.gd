class_name HollowCreature
extends Node3D
## The body of one of the Hollow. It only shows what it is told. Where it goes
## and what it wants is decided in IslandDefense.

## A slime that hops, an eye that floats, and the one they answer to.
## The last four fight on the other side, at The Center: a stone that charges,
## one that throws, their warlord, and the fire that is thrown.
enum Kind { LEECH, GAZER, HERALD, BRUTE, SLINGER, WARLORD, EMBER }
enum Mood { COMING, DRINKING, COILING, LEAPING, FLEEING, CALLING }

const RADIUS := [0.50, 0.50, 1.00, 0.72, 0.48, 1.25, 0.26]
## From the point that moves to the middle of the body.
const MIDDLE := [0.36, 0.0, 0.0, 0.95, 1.05, 1.75, 0.0]
const FIRE := Color("#ff7a2a")
const FIRE_CORE := Color("#ffe2a8")

static var _shapes := {}

var kind := Kind.LEECH
var mood := Mood.COMING
var _body := MeshInstance3D.new()
var _arms: Array[MeshInstance3D] = []
var _thread := MeshInstance3D.new()
var _thread_light := ShaderMaterial.new()
var _finish: ShaderMaterial
var _clock := randf() * 10.0
var _flash := 0.0
var _heat := 0.6
var _squash := 0.0
var _squash_speed := 0.0
var _last := Vector3.INF
var _fall := 0.0
var _lean := Vector2.ZERO
var _birth := 0.0
var _stride := randf() * 6.0
var _raised := 0.0
var _drinking := 0.0

static func make(which: Kind) -> HollowCreature:
	var creature := HollowCreature.new()
	creature.kind = which
	return creature

## Builds the shapes once, for everybody.
static func prepare() -> void:
	if _shapes.is_empty():
		_shapes = {Kind.LEECH: _forge_leech(), Kind.GAZER: _forge_gazer(), Kind.HERALD: _forge_herald(), "arm": _forge_arm(),
			Kind.BRUTE: AshForge.brute(), Kind.SLINGER: AshForge.slinger(), Kind.WARLORD: AshForge.warlord(), Kind.EMBER: AshForge.ember(),
			"fist": AshForge.arm(), "great fist": AshForge.arm(1.75)}

func _ready() -> void:
	prepare()
	_finish = HollowForge.finish(1.0, 0.9 if kind == Kind.LEECH else 0.45)
	_finish.set_shader_parameter("sway", 1.0 if kind in [Kind.GAZER, Kind.HERALD] else 0.0)
	if is_ash(kind):
		_finish.set_shader_parameter("null_light", FIRE)
		_finish.set_shader_parameter("null_core", FIRE_CORE)
		_finish.set_shader_parameter("gloss", 0.0)
	_body.mesh = _shapes[kind]
	_body.material_override = _finish
	add_child(_body)
	if kind == Kind.HERALD:
		for side: int in [-1, 1]:
			var arm := MeshInstance3D.new()
			arm.mesh = _shapes["arm"]
			arm.material_override = _finish
			arm.position = Vector3(side * 0.40, 0.42, 0.02)
			arm.scale.x = side
			_body.add_child(arm)
			_arms.append(arm)
	elif kind in [Kind.BRUTE, Kind.WARLORD]:
		for side: int in [-1, 1]:
			var arm := MeshInstance3D.new()
			arm.mesh = _shapes["fist" if kind == Kind.BRUTE else "great fist"]
			arm.material_override = _finish
			arm.position = Vector3(side * 0.66, 1.34, -0.02) if kind == Kind.BRUTE else Vector3(side * 1.18, 2.32, -0.02)
			arm.scale.x = side
			_body.add_child(arm)
			_arms.append(arm)
	_thread_light.shader = preload("res://shaders/essence_thread.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	sheet.center_offset = Vector3(0.0, 0.5, 0.0)
	_thread.mesh = sheet
	_thread.material_override = _thread_light
	_thread.top_level = true
	_thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_thread.extra_cull_margin = 1.0
	_thread.hide()
	add_child(_thread)
	_body.scale = Vector3.ONE * 0.01

## Whether it belongs to the Ashborn. All others are Hollow.
static func is_ash(which: Kind) -> bool:
	return which >= Kind.BRUTE

func radius() -> float:
	return RADIUS[kind]

func center() -> Vector3:
	return global_position + Vector3.UP * MIDDLE[kind]

## It took a hit and lives.
func struck() -> void:
	_flash = 1.0
	_squash_speed = -9.0

## Draws the creature at its place. The well is where its thread of Essence
## comes from while it drinks.
func advance(delta: float, heading: float, well: Vector3) -> void:
	_clock += delta
	_birth = minf(1.0, _birth + delta * 2.4)
	_flash = maxf(0.0, _flash - delta * 4.0)
	if not _last.is_finite():
		_last = global_position
		rotation.y = heading
	var travel := (global_position - _last) / maxf(delta, 0.0001)
	_last = global_position
	rotation.y = lerp_angle(rotation.y, heading, 1.0 - exp(-9.0 * delta))
	var wanted_heat: float = {Mood.DRINKING: 1.15, Mood.COILING: 2.3, Mood.LEAPING: 2.0, Mood.CALLING: 1.6}.get(mood, 0.65)
	_heat = lerpf(_heat, wanted_heat, 1.0 - exp(-10.0 * delta))
	_finish.set_shader_parameter("heat", _heat)
	_finish.set_shader_parameter("flash", _flash * 0.6)
	match kind:
		Kind.LEECH:
			_pose_leech(delta, travel)
		Kind.GAZER:
			_pose_afloat(delta, travel, 0.10, 0.32)
		Kind.HERALD:
			_pose_afloat(delta, travel, 0.16, 0.16)
			_pose_arms(delta)
		Kind.BRUTE, Kind.WARLORD, Kind.SLINGER:
			_pose_walker(delta, travel)
		Kind.EMBER:
			_body.scale = Vector3.ONE * ease(_birth, 0.4)
			_body.rotation += Vector3(7.0, 3.0, 0.0) * delta
	_draw_thread(delta, well)

func _pose_leech(delta: float, travel: Vector3) -> void:
	# A drop that stretches while it flies and flattens where it lands.
	if travel.y < -1.0:
		_fall = travel.y
	elif _fall < 0.0:
		_squash_speed -= minf(9.0, -_fall * 1.5)
		_fall = 0.0
	if mood == Mood.COILING:
		_squash_speed -= 14.0 * delta
	_squash_speed += (-_squash * 170.0 - _squash_speed * 11.0) * delta
	_squash = clampf(_squash + _squash_speed * delta, -0.48, 0.5)
	var stretch := clampf(_squash + clampf(absf(travel.y) * 0.05, 0.0, 0.26) + sin(_clock * 3.1) * 0.03, -0.5, 0.6)
	if mood == Mood.DRINKING:
		stretch += sin(_clock * 6.5) * 0.09
	var wide := 1.0 / sqrt(1.0 + stretch)
	_body.scale = Vector3(wide, 1.0 + stretch, wide) * ease(_birth, 0.4)

func _pose_afloat(delta: float, travel: Vector3, bob: float, lean: float) -> void:
	var local := travel.rotated(Vector3.UP, -rotation.y)
	var wanted := Vector2(clampf(local.z, -4.0, 4.0), clampf(-local.x, -4.0, 4.0)) * lean * 0.25
	_lean = _lean.lerp(wanted, 1.0 - exp(-5.0 * delta))
	_body.rotation = Vector3(_lean.x + sin(_clock * 1.3) * 0.05, 0.0, _lean.y + sin(_clock * 0.9) * 0.05)
	_squash_speed += (-_squash * 150.0 - _squash_speed * 9.0) * delta
	_squash = clampf(_squash + _squash_speed * delta, -0.4, 0.4)
	_body.position.y = sin(_clock * 2.1) * bob
	_body.scale = Vector3.ONE * (1.0 + _squash * 0.6) * ease(_birth, 0.4)

func _pose_arms(_delta: float) -> void:
	var raised := clampf((_heat - 1.15) * 2.0, 0.0, 1.0)
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		var swing := sin(_clock * 1.7 + i * 1.4) * 0.16
		_arms[i].rotation = Vector3(swing - raised * 1.5, 0.0, side * (0.22 + raised * 0.75 + sin(_clock * 1.1 + i) * 0.06))

## Heavy steps, from one leg onto the other. Fists go up before a blow.
func _pose_walker(delta: float, travel: Vector3) -> void:
	var heavy := kind == Kind.WARLORD
	var pace := Vector2(travel.x, travel.z).length()
	_stride += delta * pace * (1.5 if heavy else 2.9)
	var step := clampf(pace * 0.5, 0.0, 1.0)
	_squash_speed += (-_squash * 150.0 - _squash_speed * 10.0) * delta
	_squash = clampf(_squash + _squash_speed * delta, -0.25, 0.25)
	_raised = move_toward(_raised, 1.0 if mood in [Mood.COILING, Mood.LEAPING] else 0.0, delta * (5.0 if mood == Mood.COILING else 9.0))
	var charge := 1.0 if mood == Mood.LEAPING else 0.0
	_lean.x = lerpf(_lean.x, -0.42 * charge + 0.16 * _raised * (1.0 - charge), 1.0 - exp(-9.0 * delta))
	_body.rotation = Vector3(_lean.x, sin(_stride) * 0.10 * step, sin(_stride) * 0.085 * step)
	_body.position.y = absf(cos(_stride)) * 0.07 * step + sin(_clock * 1.8) * 0.012
	_body.scale = Vector3(1.0 - _squash * 0.4, 1.0 + _squash, 1.0 - _squash * 0.4) * ease(_birth, 0.4)
	for i in _arms.size():
		var side := -1.0 if i == 0 else 1.0
		var swing := sin(_stride + i * PI) * 0.45 * step
		_arms[i].rotation = Vector3(lerpf(swing, 2.5 - charge * 1.3, _raised), 0.0, side * (0.10 + 0.05 * sin(_clock + i)))

func _draw_thread(delta: float, well: Vector3) -> void:
	_drinking = move_toward(_drinking, 1.0 if mood == Mood.DRINKING else 0.0, delta * 3.0)
	_thread.visible = _drinking > 0.01
	if not _thread.visible:
		return
	var here := center()
	var along := here - well
	_thread.global_transform = Transform3D(Basis(Vector3.RIGHT, along, Vector3.BACK), well)
	_thread_light.set_shader_parameter("strength", _drinking * (1.6 if kind == Kind.HERALD else 1.0))
	_thread_light.set_shader_parameter("width", 0.62 if kind == Kind.HERALD else 0.30)

# --- Shapes ---

static func _forge_leech() -> ArrayMesh:
	var surface := HollowForge.begin()
	var skin := Color("#2a1f40")
	HollowForge.ball(surface, Vector3(0, 0.30, 0.02), Vector3(0.49, 0.37, 0.53), skin, false, 22, 13, 0.05)
	for i in 7:
		# Its foot spreads out in drops.
		var turn := i * TAU / 7.0 + 0.3
		HollowForge.ball(surface, Vector3(cos(turn) * 0.42, 0.075, sin(turn) * 0.45), Vector3(0.16, 0.095, 0.16), skin, false, 9, 6)
	HollowForge.ball(surface, Vector3(0, 0.37, -0.37), Vector3(0.215, 0.205, 0.16), skin, true, 18, 12)
	# A heavy brow, and the two blades that all of them carry.
	HollowForge.blade(surface, [Vector3(-0.26, 0.47, -0.42), Vector3(-0.10, 0.575, -0.50), Vector3(0.10, 0.575, -0.50), Vector3(0.26, 0.47, -0.42)], 0.07, 0.05, Vector3.FORWARD, HollowForge.PLATE)
	for side: float in [-1.0, 1.0]:
		HollowForge.blade(surface, [Vector3(side * 0.20, 0.50, -0.14), Vector3(side * 0.31, 0.74, -0.06), Vector3(side * 0.34, 0.93, 0.14), Vector3(side * 0.27, 1.04, 0.42)], 0.10, 0.045, Vector3(side, 0.2, 0), HollowForge.PLATE)
		HollowForge.blade(surface, [Vector3(side * 0.40, 0.40, 0.08), Vector3(side * 0.60, 0.50, 0.24), Vector3(side * 0.66, 0.52, 0.52)], 0.07, 0.035, Vector3.UP, HollowForge.EDGE)
	HollowForge.blade(surface, [Vector3(0, 0.58, 0.10), Vector3(0, 0.70, 0.34), Vector3(0, 0.62, 0.66)], 0.09, 0.05, Vector3.RIGHT, HollowForge.PLATE)
	return surface.commit()

static func _forge_gazer() -> ArrayMesh:
	var surface := HollowForge.begin()
	HollowForge.ball(surface, Vector3.ZERO, Vector3(0.335, 0.335, 0.335), Color("#1f1730"), true, 26, 18)
	# A crescent over the top and one below, like a helmet that never closes.
	HollowForge.blade(surface, HollowForge.arc(Vector3(0, 0.02, 0.02), Vector2(0.44, 0.44), 0.42, 2.75, 10), 0.15, 0.10, Vector3.RIGHT, HollowForge.PLATE)
	HollowForge.blade(surface, [Vector3(0, 0.42, 0.10), Vector3(0, 0.62, 0.32), Vector3(0, 0.70, 0.66), Vector3(0, 0.62, 1.02)], 0.10, 0.05, Vector3.RIGHT, HollowForge.PLATE)
	HollowForge.blade(surface, HollowForge.arc(Vector3(0, -0.02, 0.02), Vector2(0.42, 0.42), -0.62, -2.5, 8), 0.11, 0.08, Vector3.RIGHT, HollowForge.PLATE)
	for side: float in [-1.0, 1.0]:
		HollowForge.blade(surface, [Vector3(side * 0.30, 0.10, -0.12), Vector3(side * 0.47, 0.16, 0.12), Vector3(side * 0.58, 0.28, 0.44), Vector3(side * 0.60, 0.46, 0.80)], 0.12, 0.045, Vector3(side, 0, 0.3), HollowForge.EDGE)
		HollowForge.blade(surface, [Vector3(side * 0.28, -0.14, -0.05), Vector3(side * 0.40, -0.26, 0.20), Vector3(side * 0.42, -0.42, 0.52)], 0.08, 0.035, Vector3(side, 0, 0.3), HollowForge.PLATE)
	# Splinters that trail behind on nothing at all.
	for i in 4:
		HollowForge.splinter(surface, Transform3D(Basis(Vector3.RIGHT, -PI * 0.5 + 0.1 * i), Vector3(0.05 * sin(i * 2.0), -0.04 - 0.05 * i, 0.52 + i * 0.21)),
			Vector3(0.085 - i * 0.015, 0.24 - i * 0.03, 0.085 - i * 0.015), HollowForge.LIT if i % 2 == 1 else HollowForge.PLATE, 0.9 if i % 2 == 1 else 0.0)
	return surface.commit()

static func _forge_herald() -> ArrayMesh:
	var surface := HollowForge.begin()
	# Head: no face, one slit of light, and the great crescent.
	HollowForge.ball(surface, Vector3(0, 1.16, -0.10), Vector3(0.21, 0.30, 0.25), Color("#1f1730"), true, 20, 14)
	HollowForge.blade(surface, [Vector3(0, 1.28, -0.34), Vector3(0, 1.58, -0.14), Vector3(0, 1.72, 0.26), Vector3(0, 1.62, 0.76), Vector3(0, 1.38, 1.18)], 0.20, 0.10, Vector3.RIGHT, HollowForge.PLATE)
	for side: float in [-1.0, 1.0]:
		HollowForge.blade(surface, [Vector3(side * 0.18, 1.20, -0.26), Vector3(side * 0.30, 1.40, -0.02), Vector3(side * 0.36, 1.50, 0.34), Vector3(side * 0.30, 1.46, 0.80)], 0.12, 0.05, Vector3(side, 0, 0.2), HollowForge.EDGE)
		HollowForge.blade(surface, [Vector3(side * 0.15, 0.98, -0.30), Vector3(side * 0.19, 0.84, -0.34), Vector3(side * 0.10, 0.70, -0.40)], 0.07, 0.04, Vector3(side, 0, 0), HollowForge.PLATE)
		# Shoulder plates, like broken wings.
		HollowForge.blade(surface, [Vector3(side * 0.16, 0.58, -0.10), Vector3(side * 0.52, 0.80, 0.02), Vector3(side * 0.86, 0.92, 0.24), Vector3(side * 1.12, 0.84, 0.58)], 0.20, 0.09, Vector3(0, 1, -0.4), HollowForge.PLATE)
		HollowForge.blade(surface, [Vector3(side * 0.14, 0.50, -0.20), Vector3(side * 0.32, 0.30, -0.16), Vector3(side * 0.26, 0.02, -0.06), Vector3(side * 0.08, -0.28, 0.02)], 0.17, 0.08, Vector3(side * 0.5, 0, -1), HollowForge.PLATE)
		HollowForge.blade(surface, [Vector3(side * 0.22, 0.02, 0.06), Vector3(side * 0.30, -0.34, 0.16), Vector3(side * 0.22, -0.78, 0.40), Vector3(side * 0.30, -1.20, 0.80)], 0.17, 0.05, Vector3(side, 0, 0.4), HollowForge.EDGE)
	HollowForge.blade(surface, [Vector3(0, 0.98, -0.02), Vector3(0, 0.80, 0.05), Vector3(0, 0.52, 0.03)], 0.12, 0.11, Vector3.RIGHT, HollowForge.PLATE)
	HollowForge.ball(surface, Vector3(0, 0.40, 0.03), Vector3(0.31, 0.38, 0.23), Color("#1f1730"), false, 14, 9)
	HollowForge.splinter(surface, Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0, 0.34, -0.20)), Vector3(0.09, 0.46, 0.06), HollowForge.LIT, 1.4)
	# It has no legs. The body runs out into a single long blade.
	HollowForge.blade(surface, [Vector3(0, 0.12, 0.02), Vector3(0, -0.34, 0.06), Vector3(0, -0.86, 0.22), Vector3(0, -1.46, 0.58)], 0.20, 0.15, Vector3.RIGHT, HollowForge.PLATE)
	for i in 3:
		HollowForge.splinter(surface, Transform3D(Basis(Vector3.RIGHT, 2.5), Vector3(0.10 * (i - 1), -1.30 - i * 0.16, 0.86 + i * 0.20)), Vector3(0.07, 0.30, 0.07), HollowForge.LIT, 0.8)
	return surface.commit()

static func _forge_arm() -> ArrayMesh:
	var surface := HollowForge.begin()
	HollowForge.blade(surface, [Vector3(-0.08, 0.12, 0), Vector3(0.18, -0.22, 0.02), Vector3(0.22, -0.60, -0.05)], 0.16, 0.10, Vector3.FORWARD, HollowForge.PLATE)
	HollowForge.blade(surface, [Vector3(0.21, -0.44, -0.02), Vector3(0.30, -0.80, -0.20), Vector3(0.22, -1.16, -0.44)], 0.17, 0.08, Vector3.FORWARD, HollowForge.EDGE)
	for i in 3:
		var spread := (i - 1) * 0.10
		HollowForge.blade(surface, [Vector3(0.22, -1.06, -0.36), Vector3(0.24 + spread, -1.28, -0.54), Vector3(0.20 + spread * 1.7, -1.44, -0.80 + absf(spread))], 0.045, 0.028, Vector3.RIGHT, HollowForge.PLATE)
	HollowForge.splinter(surface, Transform3D(Basis(Vector3.RIGHT, 0.4), Vector3(0.25, -0.62, -0.10)), Vector3(0.05, 0.22, 0.05), HollowForge.LIT, 1.2)
	return surface.commit()
