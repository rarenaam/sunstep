class_name VillageBuildings
extends Node3D

const PLASTER := Color("#e3cfa6", Surfaces.PLASTER)
const TIMBER := Color("#725645", Surfaces.WOOD)
const BOARD := Color("#384947")
const PANE := Color("#ffc46b", Surfaces.GLASS)
const FLAME := Color("#ffc46b", Surfaces.LAMP)
const TEAL := Color("#427c74")
const IRON := Color("#39454a", Surfaces.METAL)
const BRASS := Color("#f1c373", Surfaces.METAL)
const BENCH := Color("#a98850", Surfaces.WOOD)
const STONE := Color("#9a9984", Surfaces.STONE)
const AUBURN := Color("#b0634a", Surfaces.TILE)
const CANVAS := [Color("#efe2bf", Surfaces.CLOTH), Color("#dcb878", Surfaces.CLOTH)]

var _rotor: Node3D

func build() -> void:
	_cottage(ExpansionLayout.LODGE, "TRAIL LODGE", Color("#cf9468", Surfaces.PLASTER), Color("#4f6b72", Surfaces.TILE), -0.09)
	_cottage(ExpansionLayout.COTTAGE, "BRIDGE HOUSE", Color("#8fb3a8", Surfaces.PLASTER), AUBURN, 0.07)
	_cottage(ExpansionLayout.STORE, "WILLOW STORES", Color("#d8b67e", Surfaces.PLASTER), Color("#5d7f68", Surfaces.TILE), 0.03)
	_windmill()
	for point: Vector2 in [Vector2(-12.2, 8.8), Vector2(2.3, 11.6), Vector2(5.9, 1.1), Vector2(-11.6,15.1)]:
		_lantern(ExpansionLayout.ground(point))
	_bench(ExpansionLayout.ground(Vector2(-11.4,11.9)), 0.31)
	_bench(ExpansionLayout.ground(ExpansionLayout.MILL + Vector2(2.1,1.85)), -0.13)
	WorldKit.bake_blocks(self)

func _process(delta: float) -> void:
	if _rotor != null:
		_rotor.rotate_z(delta * 0.56)

func _cottage(point: Vector2, caption: String, wall: Color, roof: Color, angle: float) -> void:
	var house := Node3D.new()
	house.name = caption.capitalize().replace(" ", "")
	house.position = ExpansionLayout.ground(point)
	house.rotation.y = angle
	add_child(house)
	var width := 4.18
	var depth := 3.95
	WorldKit.block(house, Vector3(0, 0.12, 0), Vector3(width + 0.32, 0.38, depth + 0.34), STONE, 0.095, true)
	WorldKit.block(house, Vector3(0, 1.20, 0), Vector3(width, 2.16, depth), wall, 0.095, true)
	for x in [-width * 0.45, width * 0.45]:
		WorldKit.block(house, Vector3(x, 1.25, depth * 0.503), Vector3(0.13, 2.1, 0.13), TIMBER, 0.025)
	var gable := PrismMesh.new()
	gable.size = Vector3(width, 1.02, depth - 0.03)
	WorldKit.piece(house, WorldKit.faceted_mesh(gable.get_faces()), Vector3(0, 2.73, 0), PLASTER.lightened(0.08))
	for side: int in [-1, 1]:
		var horizontal := width * 0.5 + 0.22
		var slope := -side * atan2(1.09, horizontal)
		var length := Vector2(horizontal, 1.09).length()
		var base := Vector3(side * horizontal * 0.5, 2.81, 0)
		var axis := Basis(Vector3.BACK, slope)
		var sheet := WorldKit.block(house, base, Vector3(length + 0.06, 0.19, depth + 0.52),
			roof, 0.044, true)
		sheet.basis = axis
		for row in 4:
			var u := (float(row) - 1.5) * length / 4.0
			for i in 8:
				var z := (float(i) - 3.5) * (depth + 0.38) / 8.0
				var tint := roof.lightened(0.035 + (row * 3 + i * 7) % 5 * 0.022)
				var tile := WorldKit.block(house, base + axis * Vector3(u,0.107,z),
					Vector3(length / 4.0 + 0.014, 0.058, (depth + 0.39) / 8.0 - 0.012), tint, 0.021)
				tile.basis = axis
		var bar := WorldKit.block(house, base + axis * Vector3(0, -0.012, depth * 0.5 + 0.25),
			Vector3(length + 0.08,0.16,0.11),TIMBER,0.024)
		bar.basis = axis
	WorldKit.block(house, Vector3(0,3.407,0), Vector3(0.21,0.16,depth+0.55), roof.darkened(0.24),0.066)
	var x_chimney := -1.17
	WorldKit.block(house, Vector3(x_chimney, 3.15,-1.03), Vector3(0.56,1.04,0.56), STONE,0.065,true)
	for h in [3.05,3.32,3.58]:
		WorldKit.block(house,Vector3(x_chimney,h,-1.03), Vector3(0.64,0.10,0.64), PLASTER,0.028)
	WorldKit.block(house,Vector3(x_chimney,3.72,-1.03),Vector3(.68,.13,.68),roof.darkened(.26),.035)
	_facade(house, width, depth, caption, roof)
	_roof_steps(house, width, depth, roof)

func _facade(house: Node3D, width: float, depth: float, caption: String, roof: Color) -> void:
	var front := depth * 0.5
	var door := Vector3(0, 0.98, front + 0.042)
	WorldKit.block(house, door, Vector3(1.03,1.65,0.16), TIMBER,0.09)
	WorldKit.block(house, door + Vector3(0,0.017,0.103), Vector3(.80,1.47,0.076), TEAL.darkened(0.12),0.058)
	for slat in [-0.20, 0.0, 0.20]:
		WorldKit.block(house, door + Vector3(slat,0.012,0.146), Vector3(.019,1.37,.020),TEAL.lightened(.11),.005)
	WorldKit.block(house, door + Vector3(.27,-.11,.16), Vector3(.073,.073,.043),BRASS,.029)
	WorldKit.block(house, Vector3(0,.14,front+.23), Vector3(1.30,.26,.56), STONE,.07,true)
	for side: int in [-1,1]:
		var x := side * width * 0.316
		var window := Vector3(x,1.38,front+.055)
		WorldKit.block(house, window, Vector3(.94,.82,.16), TIMBER,.074)
		WorldKit.block(house, window + Vector3(0,0,.094), Vector3(.68,.60,.053), TIMBER,.039)
		for p in [-1,1]:
			for q in [-1,1]:
				var reflection := Vector3(float(p)*.147, float(q)*.127, .131)
				WorldKit.block(house, window + reflection, Vector3(.26,.205,.028), PANE,.013)
		WorldKit.block(house, Vector3(x,.942,front+.15),Vector3(1.05,.10,.39),PLASTER,.038)
		WorldKit.firm(WorldKit.block(house, Vector3(x,.91,front+.29),Vector3(.82,.18,.27),roof,.043))
		_flowers(house, Vector3(x,.982,front+.29))
	# What the windows shine on.
	Lamplight.hang(house, Vector3(0.0, 1.35, front + 0.95), 1.1, 5.0, 0.0)
	var arch := Vector3(0,2.045,front+0.12)
	WorldKit.block(house, arch, Vector3(1.75,0.31,0.11), BOARD,0.047)
	WorldKit.text_plate(house,caption,arch + Vector3.BACK * 0.066,42,.0033,PLASTER)

func _roof_steps(house: Node3D, width: float, depth: float, roof: Color) -> void:
	var path_x := width * 0.5 + 0.83
	var side_z := depth * 0.43
	var elevations := [0.52,1.02,1.55]
	for i in elevations.size():
		var top: float = elevations[i]
		var point := Vector3(path_x, top * 0.5 - 0.06, side_z - i * 0.94)
		WorldKit.block(house, point, Vector3(1.26,top+.12,.91), TIMBER.lightened(0.12),0.074,true)
		WorldKit.block(house, point + Vector3.UP * (top * 0.5 + .025), Vector3(1.29,.10,.94), BENCH.lightened(0.12),.036)
		for side in [-1,1]:
			WorldKit.block(house, point+Vector3(side*.43,0,.465),Vector3(.06,top*.89,.024),TIMBER,.011)
	var porch := Vector3(width * .29,1.67,depth * .5 + .47)
	WorldKit.block(house,porch,Vector3(1.8,.17,1.24),roof.lightened(.09),.056,true)
	WorldKit.block(house,Vector3(path_x,2.12,-.94),Vector3(1.62,.18,1.50), roof,.057,true)

func _windmill() -> void:
	var mill := Node3D.new()
	mill.name = "Willow Mill"
	mill.position = ExpansionLayout.ground(ExpansionLayout.MILL)
	add_child(mill)
	for part: Array in [[WorldKit.round_mesh(1.64, 1.12, 3.86), 1.89, PLASTER], [WorldKit.round_mesh(1.80, 1.68, 0.55), 0.20, STONE]]:
		WorldKit.piece(mill, part[0], Vector3(0, part[1], 0), part[2])
		WorldKit.collider(mill, (part[0] as Mesh).create_convex_shape(), Vector3(0, part[1], 0))
	# Five overlapping rows of shingles, together the cap.
	WorldKit.collider(mill, WorldKit.round_mesh(1.40, 0.10, 1.58).create_convex_shape(), Vector3(0, 4.44, 0))
	for row in 5:
		WorldKit.piece(mill, WorldKit.round_mesh(1.40 - row * 0.246, 1.10 - row * 0.246, 0.345),
			Vector3(0, 3.82 + row * 0.308, 0), AUBURN.lightened(0.03 * (row % 2)).darkened(0.02 * row))
	WorldKit.block(mill, Vector3(0, 2.80, 1.27), Vector3(.56, .62, .16), TIMBER, .05)
	for side: int in [-1, 1]:
		WorldKit.block(mill, Vector3(side * .115, 2.80, 1.355), Vector3(.20, .46, .03), PANE, .012)
	Lamplight.hang(mill, Vector3(0.0, 2.80, 1.75), 1.2, 4.5, 0.45)
	WorldKit.block(mill, Vector3(0,.85,1.35), Vector3(.74,1.39,.16), TEAL,.08)
	WorldKit.block(mill, Vector3(0,1.59,1.92), Vector3(2.36,.18,1.04), AUBURN,.055,true)
	WorldKit.block(mill,Vector3(-1.3,.32,2.19),Vector3(.92,.64,.90),STONE,.07,true)
	WorldKit.block(mill,Vector3(-.84,.56,1.83),Vector3(.89,1.11,.74), TIMBER,.07,true)
	WorldKit.text_plate(mill,"WILLOW MILL",Vector3(0,2.2,1.34),48,.0037,BOARD)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0,3.6,1.46)
	mill.add_child(_rotor)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI * 0.5
		_rotor.add_child(arm)
		WorldKit.block(arm,Vector3(0,1.31,0),Vector3(.107,2.49,.14),TIMBER,.029)
		for j in 4:
			WorldKit.block(arm,Vector3(.235,1.02+j*.31,.065),Vector3(.50,.305,.053),CANVAS[j % 2],.029)
	WorldKit.block(_rotor,Vector3.ZERO,Vector3(.44,.44,.28),TIMBER,.029)
	# The sails turn, so they get a mesh of their own.
	WorldKit.bake_blocks(_rotor)

func _flowers(parent: Node3D, at: Vector3) -> void:
	for i in 5:
		var point := at + Vector3((i - 2.0) * 0.14, 0.08 + (i % 3) * .046, 0.03 * sin(i * 3.3))
		WorldKit.beam(parent, Vector3(point.x,at.y,point.z), point, .033, .035, Color("#6a875d"))
		var tint := Color("#efb36c") if i % 2 == 0 else Color("#e78b81")
		WorldKit.block(parent,point,Vector3(.139,.086,.128),tint,.042)

func _lantern(at: Vector3) -> void:
	WorldKit.firm(WorldKit.block(self,at+Vector3.UP*.15,Vector3(.34,.32,.34),STONE,.077))
	WorldKit.firm(WorldKit.block(self,at+Vector3.UP*1.04,Vector3(.11,1.93,.11),TIMBER,.023))
	WorldKit.block(self,at+Vector3.UP*2.08,Vector3(.235,.31,.235),FLAME,.018)
	WorldKit.block(self,at+Vector3.UP*2.28,Vector3(.31,.10,.31),IRON,.030)
	WorldKit.block(self,at+Vector3.UP*1.88,Vector3(.31,.10,.31),IRON,.030)
	Lamplight.hang(self, at + Vector3.UP * 2.08, 3.4, 10.0)

func _bench(at: Vector3, yaw: float) -> void:
	var bench := Node3D.new()
	bench.position = at
	bench.rotation.y = yaw
	add_child(bench)
	for side in [-1,1]:
		WorldKit.firm(WorldKit.block(bench,Vector3(.57*side,.23,0),Vector3(.12,.47,.44),TIMBER,.024))
		WorldKit.block(bench,Vector3(.57*side,.50,-.22),Vector3(.11,.68,.11),TIMBER,.024)
	for i in 3:
		WorldKit.firm(WorldKit.block(bench,Vector3(0,.52,(i - 1)*.142),Vector3(1.48,.078,.125),BENCH,.024))
	WorldKit.block(bench,Vector3(0,.80,-.22),Vector3(1.50,.19,.09),BENCH,.022,true)
