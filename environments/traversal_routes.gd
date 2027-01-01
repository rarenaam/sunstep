class_name TraversalRoutes
extends Node3D

const MARKER := preload("res://scenes/trail_marker.tscn")
const TIMBER := Color("#6b5142", Surfaces.WOOD)
const PLANK := Color("#a87f5b", Surfaces.WOOD)
const MOSS := Color("#729777")
const BOULDER := Color("#7c8a6c", Surfaces.STONE)
const MINT := Color("#579e8c")
const LIGHT := Color("#ead4a6")
const CAPSTONE := Color("#c9b68c", Surfaces.STONE)
const ROPE := Color("#b9a479", Surfaces.CLOTH)
const CORAL := Color("#d2815b")
const ROCK := Color("#8f958c", Surfaces.STONE)
const BRASS := Color("#f2c774", Surfaces.METAL)

func build() -> void:
	_forest()
	_brook()
	_circuit()
	_sky_bridges()
	WorldKit.bake_blocks(self)

func _forest() -> void:
	_sign("JUNIPER WALK", "FOREST ASCENT", Vector2(-30.9,-6.1), 2.14)
	for i in ExpansionLayout.FOREST.size():
		var top := ExpansionLayout.forest_pad(i)
		_platform(top,Vector2(2.55,2.22),PLANK,i % 2 == 1)
		if i in [0,2,4,5]:
			WorldKit.edge_mark(self, top + Vector3(0,0.032,0.79),1.69,BRASS)
		if i == 2 or i == 4:
			var next := ExpansionLayout.forest_pad(i+1)
			var direction := (next-top).normalized()
			_deck(top + direction*1.04, next - direction*1.06, 1.36, PLANK)
	var trail := [Vector2(-30.8,-9.6),Vector2(-34.7,-13.1),Vector2(-37.7,-17.4)]
	for i in trail.size():
		var p := ExpansionLayout.ground(trail[i] + Vector2(0,1.5),0.13)
		WorldKit.vault_rail(self, p + Vector3.UP*0.49, 1.86, MOSS)
	var end := ExpansionLayout.forest_pad(5)
	var ridge := ExpansionLayout.ground(Vector2(-48.3,-25.6),0.10)
	_deck(end+Vector3(-.94,0,-.52), ridge, 1.39, PLANK)
	_rock(Vector3(-44.1,ValleyGround.height(-44.1,-24.4) + .25,-24.4),Vector3(1.58,.81,1.24),ROCK,true)
	_rock(Vector3(-43.0,ValleyGround.height(-43.0,-26.4) + .21,-26.4),Vector3(1.13,.63,1.49),ROCK,true)
	_sign("SUN RIDGE", "FOLLOW THE UPPER TRAIL", Vector2(-48.6,-26.1), 2.03)

## Rope bridges between the walkable islands.
func _sky_bridges() -> void:
	for crossing: Array in ExpansionLayout.SKY_BRIDGES:
		var a := ExpansionLayout.ground(crossing[0], 0.05)
		var b := ExpansionLayout.ground(crossing[1], 0.05)
		var count := roundi(a.distance_to(b) / 1.15)
		var side := (b - a).cross(Vector3.UP).normalized() * 1.02
		var previous := a
		for i in range(1, count + 1):
			var t := float(i) / count
			var next := a.lerp(b, t) + Vector3.DOWN * sin(t * PI) * 0.42
			if ValleyGround.edge_margin(Vector2(next.x, next.z)) > -0.5:
				# Over land the planks rest on the turf.
				next.y = maxf(next.y, ValleyGround.height(next.x, next.z) + 0.06)
			_deck(previous, next, 1.92, PLANK)
			for rope: Vector3 in [side, -side]:
				WorldKit.firm(WorldKit.beam(self, previous + rope + Vector3.UP * 0.92, next + rope + Vector3.UP * 0.92, 0.07, 0.07, ROPE))
				WorldKit.beam(self, next + rope, next + rope + Vector3.UP * 0.92, 0.05, 0.05, ROPE.darkened(0.10))
			previous = next
		for end: Vector3 in [a, b]:
			for rope: Vector3 in [side, -side]:
				WorldKit.block(self, end + rope + Vector3.UP * 0.42, Vector3(0.26, 1.7, 0.26), TIMBER, 0.05, true)
				WorldKit.block(self, end + rope + Vector3.UP * 1.32, Vector3(0.36, 0.14, 0.36), BRASS, 0.045)

func _brook() -> void:
	_sign("BUBBLE STEPS", "RIVERSIDE CROSSING", Vector2(4.5,-20.2), 2.13)
	for i in 8:
		var p := ExpansionLayout.stream_step(i)
		# They stand on the bed, however deep the brook is.
		var size := Vector3(1.70+(i % 3)*.10,maxf(1.13,p.y-_bed(p)),1.59+(i % 2)*.11)
		var pillar := _rock(p-Vector3.UP*size.y*.5,size, ROCK.lightened(0.033*(i%3)),true)
		pillar.rotation.y = sin(i * 2.7)*0.27
		var cap := _rock(p-Vector3.UP*.06,Vector3(size.x*.89,.13,size.z*.87),CAPSTONE,false)
		cap.rotation.y = pillar.rotation.y
		var nearby := p + Vector3(.54,-.54,-1.49 if i % 2 == 0 else 1.71)
		var foot := minf(nearby.y-.305,_bed(nearby))
		WorldKit.firm(_rock(Vector3(nearby.x,(nearby.y+.305+foot)*.5,nearby.z),Vector3(.69,nearby.y+.305-foot,.77),BOULDER,false))
	var z := ExpansionLayout.FOOTBRIDGE_Z
	var x := ValleyGround.river_center(z)
	var a := ExpansionLayout.ground(Vector2(x-8.6,z),0.06)
	var b := ExpansionLayout.ground(Vector2(x+8.8,z),0.06)
	var left := Vector3(x-4.8,0.47,z)
	var right := Vector3(x+4.4,0.47,z)
	_deck(a,left,2.43,PLANK)
	_deck(left,right,2.43,PLANK)
	_deck(right,b,2.43,PLANK)
	for offset in [-5.0,-2.7,2.9,5.0]:
		for side in [-1,1]:
			var foot := Vector3(x+offset,0.39,z+side*1.13)
			var tall := maxf(1.5,foot.y-_bed(foot))
			WorldKit.firm(WorldKit.block(self,foot-Vector3.UP*tall*.5,Vector3(.22,tall,.23),TIMBER,.045))
	for side in [-1,1]:
		for s in [-4.6,0.0,4.6]:
			WorldKit.firm(WorldKit.block(self,Vector3(x+s,.83,z+side*1.14),Vector3(.16,.76,.17),TIMBER,.034))
			WorldKit.block(self,Vector3(x+s,1.18,z+side*1.14),Vector3(.24,.12,.23),BRASS,.030)
		WorldKit.firm(WorldKit.beam(self,Vector3(x-4.6,1.03,z+side*1.14),Vector3(x+4.6,1.03,z+side*1.14),.09,.10,PLANK))
	_sign("REED BRIDGE", "EAST MEADOW", Vector2(a.x-.55,z+1.67), 2.03)

## Everything here is placed from the middle of Gale Meadow.
func _circuit() -> void:
	# These two are read by whoever comes over the bridge.
	_circuit_sign("GALE CIRCUIT", "VAULTS   /   WALLS   /   HIGH ROUTE", Vector2(-11.4,-15.0), 2.64).rotation.y = PI
	for pair: Vector2 in [Vector2(-12.1,-10.15),Vector2(-12.1,-7.2)]:
		WorldKit.vault_rail(self, ExpansionLayout.circuit(pair,0.54), 2.23, CORAL)
	var middle := ValleyGround.GALE
	var y := ExpansionLayout.circuit(Vector2(-9.4,0.25)).y
	for local_x in [-9.4,-4.75]:
		var x: float = middle.x + local_x
		var at := Vector3(x,y+1.76,middle.y+.25)
		WorldKit.block(self,at,Vector3(.84,3.88,11.4), MINT.darkened(.19),.08,true)
		for i in 7:
			var z := middle.y-4.88+i*1.71
			WorldKit.block(self,Vector3(x,y+3.696,z),Vector3(1.14,.18,1.66), TIMBER,.039,true)
			if i in [0,6]:
				WorldKit.block(self,Vector3(x,y+1.62,z),Vector3(1.09,3.29,.29),CAPSTONE,.047)
		for side in [-1,1]:
			WorldKit.block(self,Vector3(x+side*.435,y+.72,middle.y+.25),Vector3(.035,.13,10.70), CORAL,.008)
			WorldKit.block(self,Vector3(x+side*.435,y+2.55,middle.y+.25),Vector3(.035,.079,10.70), LIGHT,.008)
	_circuit_sign("WALL RUN", "SHIFT + SPACE",Vector2(-6.9,-7.29), 1.70).rotation.y = PI
	_circuit_sign("WALL KICK", "SPACE AGAIN IN THE AIR",Vector2(-7.9,8.3), 2.13)
	_mantle_blocks()
	_gap_route()
	_slide_pass()

func _mantle_blocks() -> void:
	for i in 3:
		var center := Vector2(1.05,-8.9+i*3.28)
		var high := 0.86 + i*.34
		var at := ExpansionLayout.circuit(center) + Vector3.UP*high
		WorldKit.block(self,at-Vector3.UP*(high*.5),Vector3(2.61,high,1.93),ROCK,.094,true)
		WorldKit.block(self,at+Vector3.DOWN*.056,Vector3(2.74,.139,2.03),MINT,.052,true)
		WorldKit.edge_mark(self, at+Vector3(0,.024,.72),1.87,LIGHT)
	_circuit_sign("HIGH STEP", "SPACE TOWARD THE LEDGE",Vector2(3.1,-9.5),2.08)

func _gap_route() -> void:
	var tower := ExpansionLayout.TOWER
	var top := ExpansionLayout.tower_y()
	var endpoint := ExpansionLayout.HIGH_LANDING
	var base := ExpansionLayout.ground(tower).y
	_platform(Vector3(tower.x-3.15,base+.92,tower.y+2.62),Vector2(2.2,2.20), PLANK,true)
	_platform(Vector3(tower.x-2.85,base+2.06,tower.y),Vector2(2.14,2.00),PLANK,true)
	_platform(Vector3(tower.x,top,tower.y),Vector2(2.95,2.42),MINT,true)
	_platform(Vector3(endpoint.x,top+.34,endpoint.y),Vector2(2.65,2.42),MINT,true)
	WorldKit.edge_mark(self, Vector3(tower.x+1.27,top+.032,tower.y),2.03,BRASS).rotation.y = PI*.5
	WorldKit.edge_mark(self, Vector3(endpoint.x-1.10,top+.363,endpoint.y),2.03,BRASS).rotation.y = PI*.5
	for point: Vector2 in [tower,endpoint]:
		WorldKit.firm(WorldKit.block(self,Vector3(point.x,top+.83,point.y+1.10),Vector3(.13,1.73,.14),TIMBER,.025))
		WorldKit.block(self,Vector3(point.x+.25,top+1.36,point.y+1.10),Vector3(.5,.32,.052),CORAL,.020)
	_sign("SKY GAP", "DOUBLE JUMP OR AIR DASH",Vector2(tower.x-.4,tower.y+3.44),2.26)

func _slide_pass() -> void:
	var center := ExpansionLayout.circuit(Vector2(-12.3,10.0))
	for side in [-1,1]:
		WorldKit.block(self,center+Vector3(side*1.61,.62,0),Vector3(.24,1.24,2.30),TIMBER,.052,true)
	WorldKit.block(self,center+Vector3.UP*1.19,Vector3(3.33,.36,2.26),MINT,.075,true)
	WorldKit.text_plate(self,"SLIDE",center+Vector3(0,1.18,1.154),50,.0050,LIGHT)
	for side in [-1,1]:
		WorldKit.edge_mark(self, center+Vector3(side*1.34,.034,1.91),.54,BRASS).rotation.y = PI*.5

func _platform(top: Vector3, size: Vector2, color: Color, braces: bool) -> void:
	WorldKit.block(self,top-Vector3.UP*.11,Vector3(size.x,.22,size.y),color.darkened(.19),.056,true)
	for i in 6:
		var z := (i - 2.5) * size.y/6.0
		WorldKit.block(self,top+Vector3(0,-.021,z),Vector3(size.x+.05,.052,size.y/6.0-.019),
			color.lightened(.054*(i%3)),.020)
	for side in [-1,1]:
		var bottom_y := ValleyGround.height(top.x+side*size.x*.35,top.z)-.13
		var leg := maxf(.4,top.y-bottom_y)
		WorldKit.firm(WorldKit.block(self,Vector3(top.x+side*size.x*.35,top.y-leg*.51,top.z),
			Vector3(.23,leg,.28),TIMBER,.036))
		if braces and leg > .8:
			WorldKit.firm(WorldKit.beam(self,Vector3(top.x+side*size.x*.32,top.y-leg*.78,top.z),
				top+Vector3(0,-.17,size.y*side*.29),.141,.163,PLANK))

func _deck(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var travel := b - a
	var forward := travel.normalized()
	var right := Vector3.UP.cross(forward).normalized()
	var up := forward.cross(right)
	var frame := Basis(right,up,forward)
	var length := travel.length()
	var top := (a+b)*.5
	var deck := WorldKit.block(self,top-up*.092,Vector3(width,.185,length),TIMBER,.045,true)
	deck.basis = frame
	var count := maxi(2,roundi(length/.41))
	for i in count:
		var z := ((i+.5)/count-.5)*length
		var slat := WorldKit.block(self,top+forward*z-up*.024,Vector3(width+.065,.058,length/count-.024),
			color.lightened((i%3)*.049),.022)
		slat.basis = frame

## Just below the ground at a place.
func _bed(at: Vector3) -> float:
	return ValleyGround.height(at.x, at.z) - 0.25

func _rock(at: Vector3,size: Vector3,color: Color, solid: bool) -> MeshInstance3D:
	return WorldKit.block(self,at,size,color,minf(size.y*.36,.36),solid)

func _sign(title: String, subtitle: String, point: Vector2, width: float) -> TrailMarker:
	return _signpost(title, subtitle, ExpansionLayout.ground(point), width)

func _circuit_sign(title: String, subtitle: String, point: Vector2, width: float) -> TrailMarker:
	return _signpost(title, subtitle, ExpansionLayout.circuit(point), width)

func _signpost(title: String, subtitle: String, at: Vector3, width: float) -> TrailMarker:
	var signpost := MARKER.instantiate() as TrailMarker
	signpost.title = title
	signpost.subtitle = subtitle
	signpost.width = width
	signpost.accent = BRASS
	signpost.position = at
	add_child(signpost)
	return signpost
