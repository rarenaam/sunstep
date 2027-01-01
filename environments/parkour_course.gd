class_name ParkourCourse
extends Node3D
## Trail School on Dawn Isle, laid out in its own coordinates.

const PLATFORM := preload("res://scenes/practice_platform.tscn")
const MARKER := preload("res://scenes/trail_marker.tscn")
const CREAM := Color("#e9d39f")
const CORAL := Color("#d57c56")
const TEAL := Color("#528d80")
const TIMBER := Color("#b3895f", Surfaces.WOOD)
const DARK := Color("#664b3b", Surfaces.WOOD)
const PALE := Color("#cba879", Surfaces.WOOD)
const FOOT := Color("#c9b78f", Surfaces.STONE)

func build() -> void:
	position = ValleyGround.DAWN_ORIGIN
	_entry()
	_hops()
	_slide_lane()
	_low_rails()
	_boardwalk()
	WorldKit.bake_blocks(self)

func _ground(x: float, z: float) -> float:
	return ExpansionLayout.school(Vector2(x, z)).y - ValleyGround.DAWN_ORIGIN.y

func _low_rails() -> void:
	for i in 2:
		var point := Vector2(-7.09 - i * 0.15, -9.18 - i * 5.56)
		WorldKit.vault_rail(self, Vector3(point.x, _ground(point.x, point.y) + 0.57, point.y), 1.76, CORAL)
	_marker("LOW RAILS", "RUN STRAIGHT TO VAULT", Vector2(-5.15, -6.0), CORAL, 1.77)

func _entry() -> void:
	var center := Vector3(-10.2, 0.26, 0.75)
	for side in [-1, 1]:
		var post := center + Vector3(side * 1.82, 0.0, 0.0)
		WorldKit.block(self, post + Vector3.UP * 1.45, Vector3(0.26, 2.92, 0.29), DARK, 0.064, true)
		WorldKit.block(self, post + Vector3.UP * 0.24, Vector3(0.47, 0.52, 0.49), FOOT, 0.10)
		WorldKit.block(self, post + Vector3.UP * 2.96, Vector3(0.41, 0.15, 0.46), CORAL, 0.059)
	WorldKit.block(self, center + Vector3.UP * 2.63, Vector3(3.92, 0.57, 0.39), DARK, 0.10, true)
	WorldKit.block(self, center + Vector3(0.0, 2.65, 0.227), Vector3(3.53, 0.41, 0.08), TEAL, 0.07)
	WorldKit.text_plate(self, "TRAIL SCHOOL", center + Vector3(0, 2.66, 0.277), 62, 0.0058, CREAM)
	_chevrons(-10.20, -1.32, 3, 0.64, CORAL)
	_marker("HOP", "SPACE", Vector2(-13.9, -3.30), CORAL, 1.28)
	_marker("SLIDE", "SHIFT  +  CTRL", Vector2(0.0, -5.15), TEAL, 1.58)
	_marker("BOARDWALK", "WALK-UP ROUTE", Vector2(-21.0, -9.60), CREAM, 2.10)

func _hops() -> void:
	var stepping := [
		Vector4(-10.20, -4.7, 0.46, 2.45),
		Vector4(-10.34, -8.1, 0.83, 2.36),
		Vector4(-10.07, -11.9, 1.19, 2.36),
		Vector4(-10.58, -16.0, 1.60, 2.65),
		Vector4(-10.21, -20.3, 1.45, 2.56),
		Vector4(-10.38, -24.2, 1.02, 2.54),
	]
	for i in stepping.size():
		var marker: Vector4 = stepping[i]
		var step := PLATFORM.instantiate() as PracticePlatform
		step.position = Vector3(marker.x, _ground(marker.x, marker.y) - 0.08, marker.y)
		step.dimensions = Vector3(marker.w, marker.z + 0.08, marker.w - 0.08)
		step.cap_color = FOOT.lerp(Color("#d9d0aa", Surfaces.STONE), i * 0.10)
		step.marker_color = CORAL
		add_child(step)

	for i in 4:
		var x := -14.66 - i * 0.17
		var z := -5.5 - i * 2.5
		var curb := WorldKit.block(self, Vector3(x, _ground(x, z) + 0.12, z),
			Vector3(1.02, 0.35, 0.82), [FOOT, PALE, FOOT, TIMBER][i], 0.14, true)
		curb.rotation.y = 0.15 * i

func _slide_lane() -> void:
	var x := -2.80
	for row in 14:
		var z := -7.0 - row * 1.30
		var y := _ground(x, z)
		# Twin edge markers leave bare ground through the center of the lane.
		for side in [-1, 1]:
			var stripe := WorldKit.block(self, Vector3(x + side * 1.62, y + 0.019, z),
				Vector3(0.10, 0.042, 0.76), CREAM if row % 3 != 0 else CORAL, 0.017)
			stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chevrons(x, -10.0, 3, 0.68, CORAL)

	var gate := Node3D.new()
	gate.name = "Low slide gate"
	gate.position = Vector3(x, 0.24, -14.4)
	add_child(gate)
	for side in [-1, 1]:
		var post := Vector3(1.82 * side, 0.0, 0.0)
		WorldKit.block(gate, post + Vector3.UP * 0.70, Vector3(0.24, 1.58, 2.68), DARK, 0.082, true)
		for z in [-1.22, 1.22]:
			WorldKit.block(gate, post + Vector3(0, 0.19, z), Vector3(0.43, 0.42, 0.51), FOOT, 0.101)
	WorldKit.block(gate, Vector3(0, 1.165, 0), Vector3(3.71, 0.37, 2.65), TEAL, 0.08, true)
	for slat in 7:
		var z := -1.18 + slat * 0.39
		WorldKit.block(gate, Vector3(0, 1.38, z), Vector3(3.87, 0.115, 0.363), TIMBER, 0.044)
	for edge in [-1, 1]:
		for side in [-1, 1]:
			var stripe := WorldKit.block(gate, Vector3(side * 1.22, 1.165, edge * 1.334),
				Vector3(0.19, 0.30, 0.035), CREAM, 0.017)
			stripe.rotation.z = side * 0.36
	WorldKit.text_plate(gate, "SLIDE", Vector3(0.0, 1.174, 1.374), 50, 0.0040, CREAM)
	_chevrons(x, -18.0, 2, 0.71, TEAL)

	var duck := Node3D.new()
	duck.name = "Crouch gate"
	duck.position = Vector3(x, 0.24, -24.6)
	add_child(duck)
	for side in [-1, 1]:
		WorldKit.block(duck, Vector3(side * 1.50, 0.80, 0.0), Vector3(0.29, 1.77, 0.74), DARK, 0.060, true)
	WorldKit.block(duck, Vector3(0, 1.55, 0.0), Vector3(3.30, 0.36, 0.79), CORAL, 0.069, true)
	WorldKit.text_plate(duck, "CROUCH  /  C", Vector3(0, 1.55, 0.410), 45, 0.0040, CREAM)

func _boardwalk() -> void:
	var x := -19.12
	_ramp(x, -11.6, -17.9, 0.28, 1.42, 2.38)
	_deck(x, -17.91, -24.8, 1.42, 2.38)
	_deck(x - 0.05, -26.68, -30.4, 1.42, 2.45)
	_ramp(x, -35.1, -30.39, 0.32, 1.42, 2.43)
	for z in [-19.5, -22.6, -28.35, -30.1]:
		for side in [-1, 1]:
			WorldKit.firm(WorldKit.block(self, Vector3(x + side * 0.99, 0.76, z),
				Vector3(0.23, 1.23, 0.26), DARK, 0.05))
	for z in [-18.22, -24.36, -26.94, -30.08]:
		WorldKit.block(self, Vector3(x, 1.43, z), Vector3(2.42, 0.045, 0.13), CREAM, 0.015)
	_marker("GAP", "LAND PAST THE STRIPE", Vector2(-21.65, -22.9), CORAL, 1.90)

func _ramp(x: float, z0: float, z1: float, low: float, high: float, width: float) -> void:
	var angle := atan2(high - low, z0 - z1)
	if angle > PI * 0.5:
		angle -= PI
	var slope := Basis(Vector3.RIGHT, angle)
	var tangent := slope * Vector3.BACK
	var normal := slope * Vector3.UP
	var length := Vector2(z1 - z0, high - low).length()
	var top := Vector3(x, (low + high) * 0.5, (z0 + z1) * 0.5)
	var base := WorldKit.block(self, top - normal * 0.105, Vector3(width, 0.21, length),
		DARK, 0.043, true)
	base.basis = slope
	var slats := roundi(length / 0.30)
	var pitch := length / slats
	for i in slats:
		var plank := WorldKit.block(self, top + tangent * ((i + 0.5) * pitch - length * 0.5) - normal * 0.025,
			Vector3(width + 0.03, 0.052, pitch - 0.018), PALE if i % 4 == 1 else TIMBER, 0.022)
		plank.basis = slope

func _deck(x: float, z0: float, z1: float, height: float, width: float) -> void:
	var length := absf(z1 - z0)
	WorldKit.block(self, Vector3(x, height - 0.13, (z0 + z1) * 0.5),
		Vector3(width, 0.26, length), DARK, 0.067, true)
	var slats := roundi(length / 0.36)
	var pitch := length / slats
	for i in slats:
		WorldKit.block(self, Vector3(x, height - 0.038, z0 - (i + 0.5) * pitch),
			Vector3(width + 0.064, 0.08, pitch - 0.018), PALE if i % 3 == 0 else TIMBER, 0.035)

func _chevrons(x: float, z: float, count: int, spacing: float, tone: Color) -> void:
	for index in count:
		var point := z - index * spacing
		for side in [-1, 1]:
			var stripe_x := x + float(side) * 0.16
			var decal := WorldKit.block(self, Vector3(stripe_x, _ground(stripe_x, point) + 0.025, point),
				Vector3(0.107, 0.035, 0.41), tone, 0.014)
			decal.rotation.y = side * 0.86
			decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _marker(title: String, subtitle: String, point: Vector2, tone: Color, width: float) -> void:
	var signpost := MARKER.instantiate() as TrailMarker
	signpost.title = title
	signpost.subtitle = subtitle
	signpost.width = width
	signpost.accent = tone
	signpost.position = Vector3(point.x, _ground(point.x, point.y), point.y)
	add_child(signpost)
