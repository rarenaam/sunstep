class_name OldRoute
extends Node3D
## A forgotten trail out of the highland: worn paving, a broken arch, the last
## stones of a bridge and, on the far side, an anchor without a rift.

const PALE := [Color("#c6c1b3", Surfaces.STONE), Color("#b4b0a5", Surfaces.STONE), Color("#d2ccbc", Surfaces.STONE), Color("#a9a69c", Surfaces.STONE)]
const MOSS := Color("#7f9a58", Surfaces.MOSS)
const UNDERSIDE := Color("#837b8a", Surfaces.STONE)
const DULL := Color("#46536b")
const LIVING := Color("#7fe0ff")
const RADIUS := 2.02
const SEGMENTS := 18
## Ring segments that broke off, counted from the right and upwards.
const MISSING := [2, 3, 4]
const REACH := 9.0

var target: InteractionTarget
## Whoever carries a mark. The old stones answer when they come near.
var watcher: Node3D
var awake := 0.0
var _anchor := Node3D.new()
var _symbol := ShaderMaterial.new()
var _crystal := StandardMaterial3D.new()
var _rift := MeshInstance3D.new()
var _rift_light := ShaderMaterial.new()
var _echo := AudioStreamPlayer3D.new()
var _surge := 0.0
## How much of the ring remembers, from 0 to 1. The fourth stone came back as a
## flame in a lantern (see TruthJourney).
var whole := 0.0
## How far the ring holds its rift open, from 0 to 1.
var held := 0.0
var _random := RandomNumberGenerator.new()

func build() -> void:
	_random.seed = 4417
	_paving()
	_arch()
	_stones()
	_anchor.name = "Empty anchor"
	add_child(_anchor)
	_anchor.position = ExpansionLayout.ground(ExpansionLayout.OLD_ANCHOR)
	var arrival := ExpansionLayout.OLD_STONES[-1] as Vector3 - _anchor.position
	_anchor.rotation.y = atan2(arrival.x, arrival.z)
	_ring()
	_inscription()
	_spring_stones()
	_dormant_rift()
	WorldKit.bake_blocks(self)

func _paving() -> void:
	var path: Array = ExpansionLayout.OLD_PATH
	for part in path.size() - 1:
		var a: Vector2 = path[part]
		var b: Vector2 = path[part + 1]
		var steps := roundi(a.distance_to(b) / 0.92)
		for i in steps:
			for side: float in [-0.52, 0.50]:
				# Grass has taken more stones the further nobody walks.
				if _random.randf() < 0.30:
					continue
				var along := (b - a).normalized()
				var point := a.lerp(b, (i + 0.5) / steps) + along.orthogonal() * (side + _random.randf_range(-0.10, 0.10))
				var stone := WorldKit.block(self, ExpansionLayout.ground(point, -0.012), Vector3(_random.randf_range(0.66, 0.92), 0.11, _random.randf_range(0.55, 0.80)), _tone(), 0.045)
				stone.rotation = Vector3(_random.randf_range(-0.05, 0.05), _random.randf_range(-0.25, 0.25), _random.randf_range(-0.05, 0.05))
				stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _arch() -> void:
	var foot := ExpansionLayout.ground(ExpansionLayout.OLD_ARCH)
	for side: int in [-1, 1]:
		var base := foot + Vector3(side * 1.55, 0.0, 0.0)
		base.y = ValleyGround.height(base.x, base.z) - 0.1
		var courses := 5 if side < 0 else 2
		WorldKit.block(self, base + Vector3.UP * 0.18, Vector3(1.02, 0.42, 1.02), PALE[3], 0.07, true)
		for i in courses:
			var drum := WorldKit.block(self, base + Vector3(_random.randf_range(-0.03, 0.03), 0.70 + i * 0.63, 0.0), Vector3(0.72, 0.62, 0.72), _tone(), 0.07, true)
			drum.rotation.y = _random.randf_range(-0.06, 0.06)
		if side < 0:
			# What is left of the arch reaches out and stops.
			for i in 4:
				var turn := i * 0.30
				var stone := WorldKit.block(self, base + Vector3(1.55 - cos(turn) * 1.55, 3.60 + sin(turn) * 1.55, 0.0), Vector3(0.74, 0.50, 0.74), _tone(), 0.06, true)
				stone.rotation.z = -turn
		else:
			var fallen := WorldKit.block(self, base + Vector3(0.95, 0.24, 1.15), Vector3(0.74, 0.62, 0.72), _tone(), 0.07, true)
			fallen.rotation = Vector3(0.24, 0.7, 0.16)
	WorldKit.block(self, foot + Vector3(-1.55, 0.98, 0.20), Vector3(0.60, 0.44, 0.40), MOSS, 0.14)

func _stones() -> void:
	var tops: Array = ExpansionLayout.OLD_STONES
	var sizes := [Vector3(1.75, 0.52, 1.75), Vector3(1.60, 0.50, 1.55), Vector3(1.80, 0.54, 1.65), Vector3(1.40, 2.58, 1.40)]
	for i in tops.size():
		var top: Vector3 = tops[i]
		var size: Vector3 = sizes[i]
		var yaw: float = [0.04, -0.05, 0.36, 0.36][i]
		var frame := Basis(Vector3.UP, yaw)
		if i < 3:
			WorldKit.block(self, top + Vector3.DOWN * size.y * 0.5, size, _tone(), 0.09, true).rotation.y = yaw
		else:
			# A pillar of the bridge, with its capital still on. One plain shape
			# carries the runner, so nobody gets stuck below the rim of the capital.
			WorldKit.block(self, top + Vector3.DOWN * 0.16, Vector3(1.62, 0.32, 1.52), PALE[2], 0.08).rotation.y = yaw
			for course in 3:
				WorldKit.block(self, top + Vector3.DOWN * (0.69 + course * 0.75), Vector3(1.34 - course * 0.05, 0.74, 1.34), _tone(), 0.08).rotation.y = yaw + course * 0.05 - 0.05
			var shape := BoxShape3D.new()
			shape.size = Vector3(1.62, size.y, 1.52)
			WorldKit.collider(self, shape, top + Vector3.DOWN * size.y * 0.5).rotation.y = yaw
		WorldKit.moss(self, top + frame * Vector3(-0.24, 0.0, 0.20), Vector2(1.10, 0.92)).rotation.y = yaw + 0.3
		# Rubble that never let go, and the light that holds it all up.
		for j in 4:
			var rubble := WorldKit.block(self, top + frame * Vector3((j % 2 - 0.5) * 0.72, -size.y - 0.22 - (j / 2) * 0.34, (j / 2 - 0.5) * 0.42), Vector3(0.86 - j * 0.13, 0.62, 0.78 - j * 0.10), UNDERSIDE.lightened(0.05 * j), 0.10)
			rubble.rotation = Vector3(j * 0.4, j * 1.1, j * 0.3)
		_ember(top + Vector3.DOWN * (size.y + 1.02), 0.20)
	# A piece of the railing fell across the first gap. Its upper side meets the
	# edge of the second stone, so nobody trips over it in either direction.
	var a: Vector3 = tops[0] + Vector3(0.14, 0.0, -0.625)
	var b: Vector3 = tops[1] + Vector3(0.10, 0.0, 0.82)
	var railing := WorldKit.block(self, Vector3.ZERO, Vector3(0.52, 0.34, a.distance_to(b)), PALE[2], 0.06, true)
	railing.basis = Basis.looking_at(b - a)
	railing.position = (a + b) * 0.5 - railing.basis.y * 0.17
	WorldKit.block(self, tops[0] + Vector3(-0.74, 0.17, 0.05), Vector3(0.28, 0.46, 1.30), _tone(), 0.06, true)

func _ring() -> void:
	var middle := Vector3(0.0, RADIUS - 0.10, 0.0)
	for i in SEGMENTS:
		if i in MISSING:
			continue
		var turn := (i + 0.5) * TAU / SEGMENTS
		var out := Vector3(cos(turn), sin(turn), 0.0)
		var stone := WorldKit.block(_anchor, middle + out * (RADIUS + 0.16), Vector3(0.60, 0.70, 0.74 + 0.10 * (i % 2)), _tone(), 0.07, true)
		stone.rotation.z = turn
		if i in [6, 7, 9]:
			WorldKit.block(_anchor, middle + out * (RADIUS + 0.45) + Vector3(0, 0, 0.12), Vector3(0.60, 0.26, 0.62), MOSS, 0.12).rotation.z = turn - PI * 0.5
	# The pieces that broke off: two in the grass, one that still hangs there.
	var turn := (MISSING[1] + 0.5) * TAU / SEGMENTS
	var drifting := WorldKit.block(_anchor, middle + Vector3(cos(turn), sin(turn), 0.10) * (RADIUS + 0.78), Vector3(0.60, 0.70, 0.76), _tone(), 0.07)
	drifting.rotation = Vector3(0.3, 0.2, turn + 0.4)
	for piece: Array in [[Vector3(3.1, 0.20, -0.5), Vector3(0.2, 0.5, 0.3)], [Vector3(2.3, 0.16, -1.3), Vector3(0.5, 1.4, 0.1)]]:
		WorldKit.block(_anchor, piece[0], Vector3(0.60, 0.68, 0.74), _tone(), 0.07, true).rotation = piece[1]
	for step in 2:
		WorldKit.block(_anchor, Vector3(0.0, 0.02 - step * 0.10, 0.10 + step * 0.42), Vector3(3.0 + step * 0.8, 0.24, 1.5 + step * 0.4), PALE[3 - step], 0.06, true)

	# Four settings for crystals, like the four points of a mark. One is empty.
	_crystal.albedo_color = DULL
	_crystal.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side in 4:
		var out := Vector3(cos(side * PI * 0.5), sin(side * PI * 0.5), 0.0)
		if side == 0:
			continue
		var gem := MeshInstance3D.new()
		gem.mesh = _gem(Vector3(0.17, 0.44, 0.17))
		gem.material_override = _crystal
		gem.position = middle + out * (RADIUS + (0.72 if side != 3 else -0.42))
		gem.rotation.z = side * PI * 0.5 - PI * 0.5
		gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_anchor.add_child(gem)

func _inscription() -> void:
	var stone := Node3D.new()
	stone.position = Vector3(2.75, 0.0, 2.05)
	stone.rotation = Vector3(-0.16, -0.30, 0.0)
	_anchor.add_child(stone)
	WorldKit.block(stone, Vector3(0, 0.80, 0), Vector3(1.42, 1.80, 0.34), PALE[1], 0.09, true)
	WorldKit.block(stone, Vector3(0, 0.04, 0.05), Vector3(1.75, 0.34, 0.80), PALE[3], 0.08, true)
	WorldKit.block(stone, Vector3(-0.42, 1.71, 0.0), Vector3(0.52, 0.16, 0.40), MOSS, 0.07)
	for row in 3:
		var x := -0.50
		while x < 0.46:
			var width := _random.randf_range(0.06, 0.17)
			if _random.randf() < (0.80 if row < 2 else 0.35):
				var groove := WorldKit.block(stone, Vector3(x + width * 0.5, 0.52 - row * 0.12, 0.168), Vector3(width, 0.045, 0.012), Color("#5c5a58", Surfaces.STONE), 0.004)
				groove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			x += width + 0.05
	var sheet := QuadMesh.new()
	sheet.size = Vector2(1.16, 1.16)
	_symbol.shader = preload("res://shaders/carved_mark.gdshader")
	AstralPath.paint(_symbol, 5)
	_symbol.set_shader_parameter("damage", 1.0)
	var symbol := MeshInstance3D.new()
	symbol.mesh = sheet
	symbol.material_override = _symbol
	symbol.position = Vector3(0.0, 1.12, 0.176)
	symbol.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stone.add_child(symbol)

	target = preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	target.title = "Old inscription"
	target.speaker = "The empty anchor"
	target.accent = MarkEmblem.LINE
	target.reach = 2.1
	target.position = stone.position + Vector3(0.0, 0.8, 0.7)
	_anchor.add_child(target)

## Water still comes up between the stones of an old well.
func _spring_stones() -> void:
	var course := ValleyBrook.spring_course(ValleyGround.isle_at(ExpansionLayout.OLD_ANCHOR))
	var downstream := (course[1] - course[0]).normalized()
	for i in 5:
		var out := (-downstream).rotated((i - 2) * 0.62)
		var stone := WorldKit.block(self, ExpansionLayout.ground(course[0] + downstream * 0.35 + out * 0.86, 0.10),
			Vector3(0.56, 0.42 + 0.14 * (i % 2), 0.40), _tone(), 0.08, true)
		stone.rotation = Vector3(0.0, -out.angle() + PI * 0.5, _random.randf_range(-0.08, 0.08))

func _dormant_rift() -> void:
	_rift_light.shader = preload("res://shaders/rift.gdshader")
	var sheet := QuadMesh.new()
	sheet.size = Vector2(2.3, 3.5)
	sheet.material = _rift_light
	_rift.mesh = sheet
	_rift.position = Vector3(0.0, RADIUS - 0.05, 0.0)
	_rift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rift.hide()
	_anchor.add_child(_rift)
	_echo.stream = preload("res://assets/audio/anchor_echo.wav")
	_echo.bus = &"Effects"
	_echo.volume_db = 3.0
	_echo.unit_size = 9.0
	_echo.position.y = 1.6
	_anchor.add_child(_echo)

## Where to stand to read the stone.
func reading_spot() -> Vector3:
	return _anchor.to_global(Vector3(2.75, 0.0, 2.05) + Vector3(0.0, 0.0, 1.45).rotated(Vector3.UP, -0.30))

## A place around the ring, seen from the middle of its foot.
func beside(at: Vector3) -> Vector3:
	return _anchor.to_global(at)

func middle() -> Vector3:
	return beside(Vector3(0.0, RADIUS - 0.10, 0.0))

## Where the fourth stone belongs.
func setting() -> Vector3:
	return beside(Vector3(RADIUS + 0.72, RADIUS - 0.10, 0.0))

## From 0 far away to 1 beside the stones.
func nearness() -> float:
	if not is_instance_valid(watcher):
		return 0.0
	return 1.0 - smoothstep(2.5, REACH, watcher.global_position.distance_to(_anchor.global_position))

## For a moment the ring remembers its rift. It does not hold.
func stir() -> void:
	_echo.play()
	if watcher is SunskipRunner:
		(watcher as SunskipRunner).mark.flare(1.5)
	var motion := create_tween()
	motion.tween_property(self, "_surge", 1.0, 0.9).set_trans(Tween.TRANS_SINE)
	motion.tween_interval(0.85)
	motion.tween_property(self, "_surge", 0.0, 0.28).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

func _process(delta: float) -> void:
	var wanted := maxf(maxf(nearness() * 0.75, whole), maxf(_surge, held))
	awake = lerpf(awake, wanted, 1.0 - exp(-(12.0 if _surge > 0.0 else 2.2) * delta))
	if absf(awake - wanted) < 0.002 and awake < 0.002 and not _rift.visible:
		return
	var beat := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.0039)
	_symbol.set_shader_parameter("awake", clampf(awake * beat + _surge, 0.0, 1.0))
	_symbol.set_shader_parameter("bloom", _surge * 0.8)
	_crystal.albedo_color = DULL.lerp(LIVING, clampf(awake * beat * 0.45 + _surge + whole, 0.0, 1.0))
	_rift.visible = _surge > 0.01 or held > 0.01
	if _rift.visible:
		var flicker := 0.72 + 0.28 * signf(sin(Time.get_ticks_msec() * 0.043) + sin(Time.get_ticks_msec() * 0.029))
		_rift_light.set_shader_parameter("presence", maxf(_surge * flicker, held))
		_rift_light.set_shader_parameter("power", 0.6 + maxf(_surge, held))

func _ember(at: Vector3, size: float) -> void:
	var glow := MeshInstance3D.new()
	glow.mesh = _gem(Vector3(size, size * 1.9, size))
	var finish := StandardMaterial3D.new()
	finish.albedo_color = LIVING
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.material_override = finish
	glow.position = at
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glow)

func _tone() -> Color:
	return PALE[_random.randi() % PALE.size()]

## A cut crystal: a long point above, a short one below.
static func _gem(size: Vector3) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, size.y * 0.72, 0)
	var bottom := Vector3(0, -size.y * 0.42, 0)
	for i in 6:
		var a := Vector3(cos(i * TAU / 6.0) * size.x, 0, sin(i * TAU / 6.0) * size.z)
		var b := Vector3(cos((i + 1) * TAU / 6.0) * size.x, 0, sin((i + 1) * TAU / 6.0) * size.z)
		for corner: Vector3 in [top, b, a, bottom, a, b]:
			surface.add_vertex(corner)
	surface.generate_normals()
	return surface.commit()
