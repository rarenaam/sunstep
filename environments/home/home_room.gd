class_name HomeRoom
extends Node3D
## Your own room, on the evening that everything changed. The walls can only be
## seen from the inside, so the camera may hang back outside them.

const WINDOW := preload("res://shaders/home_window.gdshader")
const TICK := preload("res://assets/audio/clock_tick.wav")
const LAST_TICK := preload("res://assets/audio/clock_stop.wav")
const RAIN := preload("res://assets/audio/beyond_rain.ogg")
const HUM := preload("res://assets/audio/violet_hum.wav")
const TARGET := preload("res://scenes/interaction_target.tscn")

const WALL := Color("#8b8a93", Surfaces.CLOTH)
const CEILING := Color("#a3a09f", Surfaces.CLOTH)
const BOARDS := [Color("#7a5a45", Surfaces.WOOD), Color("#846350", Surfaces.WOOD), Color("#71533f", Surfaces.WOOD)]
const OAK := Color("#9a7450", Surfaces.WOOD)
const DARK_OAK := Color("#5c4334", Surfaces.WOOD)
const BLUE := Color("#3f6eb0", Surfaces.CLOTH)
const LINEN := Color("#d9d4cc", Surfaces.CLOTH)
const RUG := Color("#a8503f", Surfaces.CLOTH)
const IRON := Color("#3b4452", Surfaces.METAL)
const GOLD := Color("#f1c373", Surfaces.METAL)
const PAPER := Color("#e6e0d2", Surfaces.PAINT)
const INK := Color("#1b2234", Surfaces.PAINT)
## What somebody can look at: where it is, how close, and the words by the key.
const THINGS := {
	"mirror": [Vector3(-3.85, 1.1, 1.35), 1.35, "Look in the mirror"],
	"letters": [Vector3(2.55, 1.0, -2.65), 1.45, "Read the letters"],
	"medals": [Vector3(3.95, 1.2, 0.95), 1.45, "Look at the medals"],
	"window": [Vector3(-0.95, 1.1, -3.1), 1.25, "Look outside"],
	"bed": [Vector3(-2.95, 0.7, -1.0), 1.55, "Go to bed"]
}
const CLOCK := Vector3(2.75, 2.62, -3.53)

## Time goes on in here, from 1 to 0.
var flow := 1.0
var targets := {}
var rift := SkyRift.new()
var clock_hand := Node3D.new()
var _seconds := 0.0
var _rain_clock := 0.0
var _window := ShaderMaterial.new()
var _lamps: Array[Lamplight] = []
var _screen: StandardMaterial3D
var _dust := CPUParticles3D.new()
var _tick := AudioStreamPlayer3D.new()
var _rain := AudioStreamPlayer.new()
var _hum := AudioStreamPlayer3D.new()
var _flicker := 0.0

func build() -> void:
	name = "Your room"
	position = HomeLayout.at(Vector2.ZERO)
	_shell()
	_bed()
	_desk()
	_wall_things()
	_shelf()
	_mirror()
	for part: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WorldKit.bake_blocks(self, null, 40.0)
	_things()
	_light_up()
	_air()
	rift.name = "Rift"
	rift.position = Vector3(HomeLayout.RIFT.x, 0.02, HomeLayout.RIFT.y)
	rift.scale = Vector3.ONE * 0.74
	add_child(rift)
	close_rift()
	show_place(false)

## Colliders stay, pictures and sound go.
func show_place(here: bool) -> void:
	visible = here
	process_mode = Node.PROCESS_MODE_INHERIT if here else Node.PROCESS_MODE_DISABLED
	if here:
		_rain.play()
	else:
		_rain.stop()
		_hum.stop()

# --- What happens here ---

## A calm evening again.
func reset() -> void:
	flow = 1.0
	_seconds = 40.0
	_flicker = 0.0
	clock_hand.rotation.z = -_seconds * TAU / 60.0
	_dust.speed_scale = 1.0
	for lamp in _lamps:
		lamp.light_energy = lamp.strength
	close_rift()

func close_rift() -> void:
	rift.set_width(0.0, 0.0)
	rift.hide()
	_hum.stop()

## The last second falls. After this nothing moves anymore.
func stop_time() -> void:
	if flow <= 0.0:
		return
	flow = 0.0
	_dust.speed_scale = 0.0
	_flicker = 1.0
	_play(LAST_TICK, 2.0)

func open_rift(seconds: float) -> void:
	rift.show()
	rift.set_width(1.0, seconds)
	if seconds > 0.0:
		rift.surge()
	_hum.play()

func _process(delta: float) -> void:
	if flow > 0.0:
		var before := int(_seconds)
		_seconds += delta * flow
		_rain_clock += delta * flow
		if int(_seconds) != before:
			_play(TICK, -11.0)
		# The hand jumps, and trembles a moment after it did.
		clock_hand.rotation.z = -(floorf(_seconds) + 0.12 * exp(-fposmod(_seconds, 1.0) * 22.0) * sin(_seconds * 90.0)) * TAU / 60.0
	_window.set_shader_parameter("clock", _rain_clock)
	_rain.volume_db = move_toward(_rain.volume_db, -21.0 if flow > 0.0 else -60.0, delta * (9.0 if flow > 0.0 else 260.0))
	if _flicker > 0.0:
		_flicker = maxf(0.0, _flicker - delta * 0.42)
		var share := 1.0 - _flicker * (0.55 + 0.45 * signf(sin(_flicker * 71.0) + sin(_flicker * 43.0)))
		for lamp in _lamps:
			lamp.light_energy = lamp.strength * maxf(0.05, share)
		_screen.albedo_color = Color("#8168d8") * (0.9 * maxf(0.1, share))

func _play(sound: AudioStream, volume: float) -> void:
	_tick.stream = sound
	_tick.volume_db = volume
	_tick.play()

# --- Building ---

## One side of a wall: from inside a surface, from outside nothing.
func _pane(corner: Vector3, right: Vector3, up: Vector3, tint: Color) -> void:
	var a := corner
	var b := corner + right
	var c := corner + right + up
	var d := corner + up
	WorldKit.piece(self, WorldKit.faceted_mesh(PackedVector3Array([a, d, b, b, d, c])), Vector3.ZERO, tint)

func _shell() -> void:
	var half := HomeLayout.HALF
	var tall := HomeLayout.CEILING
	var boards := 23
	for i in boards:
		var wide := half.x * 2.0 / boards
		WorldKit.block(self, Vector3(-half.x + wide * (i + 0.5), -0.05, 0), Vector3(wide - 0.008, 0.10, half.y * 2.0), BOARDS[(i * 7) % 3], 0.008)
	# North, south, west and east, all looking inwards.
	_pane(Vector3(-half.x, 0, -half.y), Vector3.RIGHT * half.x * 2.0, Vector3.UP * tall, WALL)
	_pane(Vector3(half.x, 0, half.y), Vector3.LEFT * half.x * 2.0, Vector3.UP * tall, WALL)
	_pane(Vector3(-half.x, 0, half.y), Vector3.FORWARD * half.y * 2.0, Vector3.UP * tall, WALL.darkened(0.05))
	_pane(Vector3(half.x, 0, -half.y), Vector3.BACK * half.y * 2.0, Vector3.UP * tall, WALL.darkened(0.05))
	_pane(Vector3(-half.x, tall, -half.y), Vector3.RIGHT * half.x * 2.0, Vector3.BACK * half.y * 2.0, CEILING)
	WorldKit.block(self, Vector3(0, 0.07, -half.y + 0.02), Vector3(half.x * 2.0, 0.14, 0.04), LINEN, 0.01)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(self, Vector3(side * (half.x - 0.02), 0.07, 0), Vector3(0.04, 0.14, half.y * 2.0), LINEN, 0.01)
	for wall: Array in [[Vector3(0, 1.9, -half.y - 0.25), Vector3(half.x * 2.0 + 1.0, 3.8, 0.5)], [Vector3(0, 1.9, half.y + 0.25), Vector3(half.x * 2.0 + 1.0, 3.8, 0.5)],
			[Vector3(-half.x - 0.25, 1.9, 0), Vector3(0.5, 3.8, half.y * 2.0 + 1.0)], [Vector3(half.x + 0.25, 1.9, 0), Vector3(0.5, 3.8, half.y * 2.0 + 1.0)],
			[Vector3(0, tall + 0.25, 0), Vector3(half.x * 2.0 + 1.0, 0.5, half.y * 2.0 + 1.0)]]:
		_solid(wall[0], wall[1], 4)
	_solid(Vector3(0, -0.25, 0), Vector3(half.x * 2.0 + 1.0, 0.5, half.y * 2.0 + 1.0), 1)
	WorldKit.block(self, Vector3(0.15, 0.012, 0.55), Vector3(3.5, 0.024, 2.3), RUG, 0.01)
	WorldKit.block(self, Vector3(0.15, 0.018, 0.55), Vector3(3.1, 0.026, 1.9), RUG.lightened(0.16), 0.01)
	WorldKit.block(self, Vector3(0.15, 0.022, 0.55), Vector3(2.9, 0.027, 1.7), RUG.darkened(0.12), 0.01)
	# The door behind you, and what you kicked off next to it.
	_pane(Vector3(3.45, 0.0, half.y - 0.02), Vector3.LEFT * 1.10, Vector3.UP * 2.16, DARK_OAK)
	_pane(Vector3(3.36, 0.0, half.y - 0.03), Vector3.LEFT * 0.92, Vector3.UP * 2.07, OAK)
	WorldKit.block(self, Vector3(2.55, 1.02, half.y - 0.07), Vector3(0.12, 0.05, 0.07), GOLD, 0.015)
	for i in 2:
		var shoe := WorldKit.block(self, Vector3(1.86 + i * 0.17, 0.09, half.y - 0.36 + i * 0.05), Vector3(0.11, 0.14, 0.30), LINEN if i == 0 else LINEN.darkened(0.08), 0.045)
		shoe.rotation.y = -0.2 + i * 0.5

func _solid(at: Vector3, size: Vector3, layer: int) -> void:
	var box := BoxShape3D.new()
	box.size = size
	WorldKit.collider(self, box, at, layer)

func _bed() -> void:
	var at := Vector3(-3.35, 0, -2.2)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(self, at + Vector3(side * 0.80, 0.22, 0), Vector3(0.10, 0.26, 2.5), OAK, 0.02)
	WorldKit.block(self, at + Vector3(0, 0.55, -1.22), Vector3(1.76, 1.10, 0.10), OAK, 0.03)
	WorldKit.block(self, at + Vector3(0, 0.33, 1.24), Vector3(1.76, 0.62, 0.09), OAK, 0.03)
	WorldKit.block(self, at + Vector3(0, 0.39, 0), Vector3(1.58, 0.24, 2.36), LINEN, 0.08)
	WorldKit.block(self, at + Vector3(0.02, 0.47, 0.36), Vector3(1.70, 0.16, 1.66), BLUE, 0.07)
	WorldKit.block(self, at + Vector3(0.02, 0.555, -0.40), Vector3(1.71, 0.05, 0.30), BLUE.lightened(0.25), 0.02)
	var pillow := WorldKit.block(self, at + Vector3(0.05, 0.58, -0.86), Vector3(1.02, 0.18, 0.50), LINEN.lightened(0.2), 0.085)
	pillow.rotation = Vector3(0.10, 0.08, 0)
	_solid(at + Vector3(0, 0.28, 0), Vector3(1.76, 0.56, 2.5), 1)
	# The bedside table, with a book that was put away halfway.
	WorldKit.block(self, at + Vector3(1.30, 0.29, -1.05), Vector3(0.52, 0.58, 0.46), DARK_OAK, 0.025)
	WorldKit.block(self, at + Vector3(1.24, 0.60, -1.00), Vector3(0.20, 0.04, 0.28), Color("#a8443c", Surfaces.CLOTH), 0.008)
	_solid(at + Vector3(1.30, 0.29, -1.05), Vector3(0.52, 0.58, 0.46), 1)

func _desk() -> void:
	var at := Vector3(2.6, 0, -3.1)
	WorldKit.block(self, at + Vector3(0, 0.78, 0), Vector3(2.3, 0.07, 0.86), OAK, 0.02)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(self, at + Vector3(side * 1.05, 0.38, 0), Vector3(0.10, 0.76, 0.76), DARK_OAK, 0.02)
	WorldKit.block(self, at + Vector3(0.72, 0.58, 0.02), Vector3(0.58, 0.32, 0.70), DARK_OAK.lightened(0.06), 0.02)
	_solid(at + Vector3(0, 0.40, 0), Vector3(2.3, 0.80, 0.86), 1)
	WorldKit.block(self, at + Vector3(0.15, 0.84, -0.18), Vector3(0.34, 0.04, 0.22), IRON, 0.01)
	WorldKit.block(self, at + Vector3(0.15, 0.96, -0.24), Vector3(0.06, 0.24, 0.05), IRON, 0.01)
	WorldKit.block(self, at + Vector3(0.15, 1.35, -0.22), Vector3(1.20, 0.72, 0.07), INK, 0.02)
	_screen = _glow(Color("#8168d8") * 0.9)
	_card(at + Vector3(0.15, 1.35, -0.18), Vector2(1.10, 0.62), _screen)
	WorldKit.text_plate(self, "SUNSKIP", at + Vector3(0.15, 1.37, -0.17), 64, 0.0032, Color("#ffe9b8"))
	WorldKit.block(self, at + Vector3(0.12, 0.83, 0.16), Vector3(0.62, 0.03, 0.20), IRON, 0.01)
	# The letters from the hospital, on the corner where you do not have to look.
	for i in 5:
		var sheet := WorldKit.block(self, at + Vector3(-0.80 + i * 0.035, 0.820 + i * 0.006, 0.12 - i * 0.02), Vector3(0.23, 0.005, 0.32), PAPER.darkened(0.03 * (i % 2)), 0.002)
		sheet.rotation.y = [0.35, -0.12, 0.10, -0.42, 0.06][i]
	WorldKit.block(self, at + Vector3(-0.92, 0.84, -0.26), Vector3(0.16, 0.05, 0.16), IRON, 0.02)
	WorldKit.beam(self, at + Vector3(-0.92, 0.85, -0.26), at + Vector3(-1.00, 1.24, -0.28), 0.025, 0.025, IRON)
	WorldKit.beam(self, at + Vector3(-1.00, 1.24, -0.28), at + Vector3(-0.72, 1.42, -0.12), 0.025, 0.025, IRON)
	var shade := WorldKit.piece(self, WorldKit.round_mesh(0.13, 0.05, 0.16, 16), at + Vector3(-0.68, 1.38, -0.09), Color("#ffc46b", Surfaces.LAMP))
	shade.rotation = Vector3(0.3, 0, 0.5)
	# The chair, pushed back.
	var chair := at + Vector3(-0.10, 0, 0.98)
	WorldKit.block(self, chair + Vector3(0, 0.46, 0), Vector3(0.50, 0.08, 0.48), BLUE.darkened(0.3), 0.03)
	WorldKit.block(self, chair + Vector3(0, 0.80, 0.24), Vector3(0.46, 0.56, 0.06), BLUE.darkened(0.3), 0.025)
	WorldKit.block(self, chair + Vector3(0, 0.23, 0), Vector3(0.07, 0.42, 0.07), IRON, 0.01)
	WorldKit.block(self, chair + Vector3(0, 0.04, 0), Vector3(0.52, 0.05, 0.08), IRON, 0.01)
	WorldKit.block(self, chair + Vector3(0, 0.04, 0), Vector3(0.08, 0.05, 0.52), IRON, 0.01)
	_solid(chair + Vector3(0, 0.5, 0.06), Vector3(0.50, 1.0, 0.55), 4)

func _wall_things() -> void:
	var back := -HomeLayout.HALF.y
	# The window.
	var middle := Vector3(-0.95, 1.85, back)
	_window.shader = WINDOW
	_card(middle + Vector3(0, 0, 0.03), Vector2(1.93, 1.32), _window)
	for side: float in [-1.0, 1.0]:
		WorldKit.block(self, middle + Vector3(side * 1.01, 0, 0.05), Vector3(0.10, 1.54, 0.10), LINEN, 0.015)
		WorldKit.block(self, middle + Vector3(0, side * 0.71, 0.05), Vector3(2.12, 0.10, 0.10), LINEN, 0.015)
		var drape := WorldKit.block(self, middle + Vector3(side * 1.27, -0.10, 0.10), Vector3(0.42, 1.98, 0.09), Color("#4d3f63", Surfaces.CLOTH), 0.04)
		drape.rotation.y = side * 0.12
	WorldKit.block(self, middle + Vector3(0, 0, 0.05), Vector3(0.05, 1.34, 0.05), LINEN, 0.01)
	WorldKit.block(self, middle + Vector3(0, -0.76, 0.12), Vector3(2.2, 0.06, 0.24), LINEN, 0.015)
	WorldKit.beam(self, middle + Vector3(-1.55, 0.95, 0.12), middle + Vector3(1.55, 0.95, 0.12), 0.04, 0.04, GOLD)
	# The clock.
	var rim := WorldKit.piece(self, WorldKit.round_mesh(0.33, 0.33, 0.06, 32), CLOCK + Vector3(0, 0, -0.02), LINEN)
	rim.rotation.x = PI * 0.5
	_disc(CLOCK + Vector3(0, 0, 0.006), 0.325, 0.006, LINEN.darkened(0.2)).rotation.x = PI * 0.5
	_disc(CLOCK + Vector3(0, 0, 0.022), 0.29, 0.006, Color("#1a2236")).rotation.x = PI * 0.5
	for i in 12:
		var turn := i * TAU / 12.0
		var mark := WorldKit.block(self, CLOCK + Vector3(sin(turn) * 0.235, cos(turn) * 0.235, 0.030), Vector3(0.014, 0.055 if i % 3 == 0 else 0.03, 0.006), LINEN, 0.002)
		mark.rotation.z = -turn
	for hand: Array in [[0.15, 0.026, 5.9], [0.21, 0.018, 1.2]]:
		var pointer := WorldKit.block(self, CLOCK + Vector3(sin(hand[2]), cos(hand[2]), 0.0) * hand[0] * 0.45 + Vector3(0, 0, 0.036), Vector3(hand[1], hand[0], 0.006), LINEN, 0.002)
		pointer.rotation.z = -hand[2]
	clock_hand.position = CLOCK + Vector3(0, 0, 0.044)
	add_child(clock_hand)
	var needle := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(0.010, 0.25, 0.006)
	needle.mesh = shape
	needle.position.y = 0.095
	needle.material_override = _glow(Color("#4fa8ff") * 1.3)
	clock_hand.add_child(needle)
	# The poster.
	var sheet := Vector3(1.55, 2.25, back + 0.02)
	WorldKit.block(self, sheet, Vector3(0.86, 1.14, 0.02), INK, 0.004)
	WorldKit.text_plate(self, "BEYOND\nTHE RIFT", sheet + Vector3(0, 0.02, 0.018), 64, 0.0024, Color("#f1c373"))
	for i in 3:
		var tilt := WorldKit.block(self, sheet + Vector3(0, -0.36 + i * 0.03, 0.014), Vector3(0.5 - i * 0.13, 0.012, 0.004), Color("#4fa8ff", Surfaces.PAINT), 0.001)
		tilt.rotation.z = 0.1

## Medals, books, and a cup nobody was allowed to see you win.
func _shelf() -> void:
	var at := Vector3(HomeLayout.HALF.x - 0.20, 0, 0.95)
	WorldKit.block(self, at + Vector3(0, 0.95, -0.72), Vector3(0.36, 1.90, 0.06), DARK_OAK, 0.015)
	WorldKit.block(self, at + Vector3(0, 0.95, 0.72), Vector3(0.36, 1.90, 0.06), DARK_OAK, 0.015)
	for i in 4:
		WorldKit.block(self, at + Vector3(0, 0.08 + i * 0.60, 0), Vector3(0.36, 0.05, 1.42), DARK_OAK, 0.012)
	_solid(at + Vector3(0, 0.95, 0), Vector3(0.40, 1.90, 1.50), 4)
	var covers := [Color("#a8443c", Surfaces.CLOTH), Color("#3f6e60", Surfaces.CLOTH), Color("#c79a4a", Surfaces.CLOTH), Color("#4d5b8c", Surfaces.CLOTH), LINEN]
	for i in 11:
		var tall := 0.30 + 0.07 * ((i * 5) % 3)
		var book := WorldKit.block(self, at + Vector3(0.02, 0.105 + tall * 0.5, -0.62 + i * 0.075), Vector3(0.23, tall, 0.055), covers[(i * 3) % 5], 0.008)
		book.rotation.x = 0.0 if i < 9 else -0.16
	for i in 7:
		WorldKit.block(self, at + Vector3(0.02, 0.705 + 0.16, 0.10 + i * 0.07), Vector3(0.22, 0.32, 0.05), covers[(i * 2 + 1) % 5], 0.008)
	# The cup, and the medals on their ribbons.
	WorldKit.piece(self, WorldKit.round_mesh(0.07, 0.10, 0.05, 14), at + Vector3(-0.02, 1.33, 0.42), DARK_OAK)
	WorldKit.piece(self, WorldKit.round_mesh(0.025, 0.025, 0.10, 10), at + Vector3(-0.02, 1.40, 0.42), GOLD)
	WorldKit.piece(self, WorldKit.round_mesh(0.05, 0.12, 0.18, 16), at + Vector3(-0.02, 1.53, 0.42), GOLD)
	for i in 4:
		var hang := at + Vector3(-0.19, 1.74, -0.50 + i * 0.20)
		WorldKit.block(self, hang, Vector3(0.008, 0.26, 0.05), [BLUE, RUG, BLUE.lightened(0.2), covers[1]][i], 0.002)
		var medal := _disc(hang + Vector3(-0.004, -0.17, 0), 0.055, 0.016, GOLD if i < 3 else Color("#c9d2dc"))
		medal.rotation.z = PI * 0.5
		(medal.material_override as StandardMaterial3D).metallic = 0.7
		(medal.material_override as StandardMaterial3D).roughness = 0.35
	WorldKit.block(self, at + Vector3(-0.02, 2.02, 0.05), Vector3(0.26, 0.20, 0.34), Color("#c98f4d", Surfaces.CLOTH), 0.03)

func _mirror() -> void:
	var at := Vector3(-HomeLayout.HALF.x, 1.15, 1.35)
	WorldKit.block(self, at + Vector3(0.03, 0, 0), Vector3(0.06, 1.90, 0.84), OAK, 0.02)
	var silver := StandardMaterial3D.new()
	silver.albedo_color = Color("#4d5a74")
	silver.roughness = 0.24
	var glass := _card(at + Vector3(0.068, 0, 0), Vector2(0.70, 1.74), silver)
	glass.rotation.y = PI * 0.5

## A round plate, lying flat until it is turned.
func _disc(at: Vector3, radius: float, thick: float, tint: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = thick
	shape.radial_segments = 32
	shape.rings = 1
	var finish := StandardMaterial3D.new()
	finish.albedo_color = Color(tint, 1.0)
	finish.roughness = 0.8
	var plate := MeshInstance3D.new()
	plate.mesh = shape
	plate.material_override = finish
	plate.position = at
	add_child(plate)
	return plate

func _card(at: Vector3, size: Vector2, finish: Material) -> MeshInstance3D:
	var sheet := QuadMesh.new()
	sheet.size = size
	sheet.material = finish
	var card := MeshInstance3D.new()
	card.mesh = sheet
	card.position = at
	add_child(card)
	return card

func _glow(color: Color) -> StandardMaterial3D:
	var finish := StandardMaterial3D.new()
	finish.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	finish.albedo_color = color
	return finish

func _things() -> void:
	for id: String in THINGS:
		var target := TARGET.instantiate() as InteractionTarget
		target.name = "Look_" + id
		target.title = "Your room"
		target.speaker = "You"
		target.prompt = THINGS[id][2]
		target.accent = MarkEmblem.LINE
		target.reach = THINGS[id][1]
		target.position = THINGS[id][0]
		target.set_meta(&"room", id)
		add_child(target)
		targets[id] = target

func _light_up() -> void:
	for traits: Array in [[Vector3(1.92, 1.32, -3.00), 1.5, 5.2, 0.32, Lamplight.FLAME], [Vector3(-2.05, 1.05, -3.1), 0.9, 4.2, 0.0, Lamplight.FLAME],
			[Vector3(0.0, 3.0, 0.8), 2.3, 9.5, 0.0, Color("#ffdcb8")], [Vector3(2.75, 1.35, -2.5), 0.55, 3.2, 0.0, Color("#8f78ff")],
			[Vector3(-0.95, 1.9, -2.9), 0.40, 3.6, 0.0, Color("#6f8fe0")]]:
		var lamp := Lamplight.hang(self, traits[0], traits[1], traits[2], traits[3], traits[4])
		lamp.by_day = true
		_lamps.append(lamp)

## Dust in the light of the lamp. It hangs still when time does.
func _air() -> void:
	var speck := QuadMesh.new()
	speck.size = Vector2(0.012, 0.012)
	var finish := _glow(Color(1.0, 0.9, 0.75, 0.55))
	finish.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	finish.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	# A speck right in front of the lens would be a big square.
	finish.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	finish.distance_fade_min_distance = 1.0
	finish.distance_fade_max_distance = 2.2
	speck.material = finish
	_dust.mesh = speck
	_dust.amount = 60
	_dust.lifetime = 9.0
	_dust.preprocess = 9.0
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_dust.emission_box_extents = Vector3(3.6, 1.3, 2.8)
	_dust.position = Vector3(0, 1.6, 0)
	_dust.gravity = Vector3(0.006, -0.012, 0.0)
	_dust.initial_velocity_min = 0.01
	_dust.initial_velocity_max = 0.05
	_dust.spread = 180.0
	_dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust)
	_tick.position = CLOCK
	_tick.unit_size = 4.0
	_tick.bus = &"Effects"
	add_child(_tick)
	var drops := RAIN.duplicate() as AudioStreamOggVorbis
	drops.loop = true
	_rain.stream = drops
	_rain.bus = &"Ambience"
	_rain.volume_db = -21.0
	# Behind glass there is not much left of the high notes.
	_rain.pitch_scale = 0.72
	add_child(_rain)
	_hum.stream = WorldAmbience.loop(HUM)
	_hum.bus = &"Effects"
	_hum.volume_db = -8.0
	_hum.unit_size = 3.0
	_hum.position = Vector3(HomeLayout.RIFT.x, 1.5, HomeLayout.RIFT.y)
	add_child(_hum)
