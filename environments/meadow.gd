class_name Meadow
extends Node3D
## The grass on the islands you can walk on. Patches repeat a few shared meshes
## and the shader sets every blade on the ground, so a whole valley of grass
## costs little memory and no work per frame.

const GRASS := preload("res://shaders/grass.gdshader")
## How fine the map of places without grass is, in meters.
const FINE := 0.25
## Patch size, clumps per square meter, blades per clump, how far it is drawn,
## width of a blade.
const LAYERS := {
	"near": {"patch": 5.0, "density": 27.0, "blades": 4, "reach": 17.0, "width": 0.017, "height": 0.33},
	"wide": {"patch": 10.0, "density": 6.0, "blades": 6, "reach": 46.0, "width": 0.030, "height": 0.38},
	"flowers": {"patch": 10.0, "density": 0.9, "blades": 0, "reach": 24.0, "width": 0.012, "height": 0.40}
}

var _random := RandomNumberGenerator.new()
var _patches := {}
var _batches := {}
var _share := 1.0
var _home := Node3D.new()
var _beyond := Node3D.new()

func build(wellspring: EssenceLand) -> void:
	_random.seed = 70112
	for layer: String in LAYERS:
		_batches[layer] = _batch(LAYERS[layer], layer == "wide")
		_patches[layer] = []
	for world: Node3D in [_home, _beyond]:
		world.name = "Home" if world == _home else "Beyond"
		add_child(world)
	for id: String in ValleyGround.WALKABLE + [BeyondLayout.ID]:
		var isle := ValleyGround.find_isle(id)
		var map := _map(isle)
		for layer: String in LAYERS:
			var traits: Dictionary = LAYERS[layer]
			var finish := Surfaces.finish(GRASS)
			for name: String in map:
				finish.set_shader_parameter(name, map[name])
			finish.set_shader_parameter("blade_height", traits.height)
			finish.set_shader_parameter("blade_width", traits.width)
			if id == BeyondLayout.ID:
				finish.set_shader_parameter("cast", Vector3(0.40, 0.40, 0.34))
				finish.set_shader_parameter("dew", 0.08)
				finish.set_shader_parameter("blade_height", traits.height * 0.72)
			if id == "wellspring":
				finish = wellspring.plant(finish)
			_sow(isle, layer, finish, _beyond if id == BeyondLayout.ID else _home)
	set_reach(1.0)

## The valley has no name here. The grass of a mission belongs to its own land.
func show_world(world: String) -> void:
	_home.visible = world.is_empty()
	_beyond.visible = world == BeyondLayout.ID

## How much of the grass is drawn, from 0 to 1.
func set_reach(share: float) -> void:
	_share = share
	for layer: String in LAYERS:
		for patch: MultiMeshInstance3D in _patches[layer]:
			_limit(patch, layer)

func _limit(patch: MultiMeshInstance3D, layer: String) -> void:
	var end: float = LAYERS[layer].reach * _share
	patch.visible = end > 6.0
	patch.visibility_range_end = end + LAYERS[layer].patch * 0.72
	(patch.material_override as ShaderMaterial).set_shader_parameter("reach", end)

## Grass on a piece of land that comes and goes, such as that of a mission. Of
## everything that keeps it bare, only what came after `first` lies there.
func sow_drift(isle: SkyIsle, field: Node3D, first: int) -> void:
	var map := _map(isle, first)
	for layer: String in LAYERS:
		var finish := Surfaces.finish(GRASS)
		for name: String in map:
			finish.set_shader_parameter(name, map[name])
		finish.set_shader_parameter("blade_height", LAYERS[layer].height)
		finish.set_shader_parameter("blade_width", LAYERS[layer].width)
		var before: int = _patches[layer].size()
		_sow(isle, layer, finish, field)
		for i in range(before, _patches[layer].size()):
			_limit(_patches[layer][i], layer)

## That land is about to go.
func forget(field: Node3D) -> void:
	for layer: String in LAYERS:
		_patches[layer] = _patches[layer].filter(func(patch: Node) -> bool: return patch.get_parent() != field)

func _sow(isle: SkyIsle, layer: String, finish: ShaderMaterial, field: Node3D) -> void:
	var size: float = LAYERS[layer].patch
	var steps := maxi(1, roundi(size / isle.cell))
	var side := (isle.columns - 1) * isle.cell
	for row in ceili(side / size):
		for column in ceili(side / size):
			var at := isle.corner + Vector2(column, row) * size
			var low := INF
			var high := -INF
			# Only where something can grow.
			for z in steps + 2:
				for x in steps + 2:
					var i := clampi(int(row * size / isle.cell) + z, 0, isle.columns - 1) * isle.columns \
						+ clampi(int(column * size / isle.cell) + x, 0, isle.columns - 1)
					if isle.cover[i].b > 0.0 and isle.cover[i].r > -0.5:
						low = minf(low, isle.heights[i].y)
						high = maxf(high, isle.heights[i].y)
			if low > high:
				continue
			var patch := MultiMeshInstance3D.new()
			patch.name = "%s_%s_%d_%d" % [layer.capitalize(), isle.id, column, row]
			patch.multimesh = _batches[layer]
			patch.material_override = finish
			patch.position = Vector3(at.x, 0.0, at.y)
			patch.custom_aabb = AABB(Vector3(-0.3, low - 0.4, -0.3), Vector3(size + 0.6, high - low + 1.2, size + 0.6))
			patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			field.add_child(patch)
			_patches[layer].push_back(patch)

## Clumps on a loose grid. Every patch of a layer uses the same ones.
func _batch(traits: Dictionary, simple := false) -> MultiMesh:
	var side := roundi(sqrt(traits.density) * traits.patch)
	var step: float = traits.patch / side
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = _clump(traits.blades, step, simple) if traits.blades > 0 else _bloom()
	batch.instance_count = side * side
	for i in side * side:
		var at := Vector3((i % side + 0.5 + _random.randf_range(-0.42, 0.42)) * step, 0.0, (i / side + 0.5 + _random.randf_range(-0.42, 0.42)) * step)
		batch.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _random.randf() * TAU), at))
	return batch

func _clump(blades: int, spread: float, simple: bool) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in blades:
		_blade(surface, _random.randf() * TAU, Vector2.from_angle(i * TAU / blades + _random.randf()) * spread * _random.randf_range(0.15, 0.62), 0.0, simple)
	surface.index()
	return surface.commit()

## A simple blade is one triangle and does not curve.
func _blade(surface: SurfaceTool, turn: float, root: Vector2, flower: float, simple := false) -> void:
	var tone := Color(_random.randf(), _random.randf(), _random.randf(), 0.0)
	var corners := [Vector2(-1, 0), Vector2(0, 1), Vector2(1, 0)] if simple else [Vector2(-1, 0), Vector2(-1, 0.5), Vector2(1, 0), Vector2(1, 0), Vector2(-1, 0.5), Vector2(1, 0.5), Vector2(-1, 0.5), Vector2(0, 1), Vector2(1, 0.5)]
	for corner: Vector2 in corners:
		surface.set_color(tone)
		surface.set_normal(Vector3(cos(turn), 0.0, sin(turn)))
		surface.set_uv(corner)
		surface.set_uv2(Vector2(flower, 0.0))
		surface.add_vertex(Vector3(root.x, 0.0, root.y))

## Three small flowers on thin stems.
func _bloom() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:
		var root := Vector2.from_angle(i * 2.1) * _random.randf_range(0.05, 0.22)
		var turn := _random.randf() * TAU
		_blade(surface, turn, root, 0.4)
		var tone := Color(_random.randf(), _random.randf(), _random.randf(), 0.0)
		for petal in 5:
			for corner: Vector2 in [Vector2.ZERO, Vector2.from_angle((petal - 0.40) * TAU / 5.0) * 0.030, Vector2.from_angle((petal + 0.40) * TAU / 5.0) * 0.030]:
				surface.set_color(Color(tone, 0.0))
				surface.set_normal(Vector3(cos(turn), 0.0, sin(turn)))
				surface.set_uv(Vector2(corner.x, 1.0))
				surface.set_uv2(Vector2(1.0, corner.y))
				surface.add_vertex(Vector3(root.x, 0.0, root.y))
	surface.index()
	return surface.commit()

## What the shader has to know about an island: how high it lies, where grass
## can grow and in which green.
func _map(isle: SkyIsle, first := 0) -> Dictionary:
	var side := isle.columns
	var lay := PackedFloat32Array()
	var turf := PackedByteArray()
	lay.resize(side * side * 4)
	turf.resize(side * side * 3)
	for i in side * side:
		var about := isle.cover[i]
		var at := isle.heights[i]
		var level := absf(isle.heights[mini(i + 1, side * side - 1)].y - at.y) + absf(isle.heights[mini(i + side, side * side - 1)].y - at.y)
		if level > isle.cell * 1.05:
			about.b = 0.0
		if isle.id == "dawn":
			# The training field is kept short.
			about.r = minf(about.r, lerpf(6.0, 0.05, ValleyGround.course_weight(at.x - ValleyGround.DAWN_ORIGIN.x, at.z - ValleyGround.DAWN_ORIGIN.z)))
		lay[i * 4] = at.y
		lay[i * 4 + 1] = about.r
		lay[i * 4 + 2] = about.g
		lay[i * 4 + 3] = about.b
		turf[i * 3] = isle.greens[i].r8
		turf[i * 3 + 1] = isle.greens[i].g8
		turf[i * 3 + 2] = isle.greens[i].b8
	var fine := ceili((side - 1) * isle.cell / FINE)
	return {
		"lay_of_land": ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RGBAF, lay.to_byte_array())),
		"turf": ImageTexture.create_from_image(Image.create_from_data(side, side, false, Image.FORMAT_RGB8, turf)),
		"kept_clear": ImageTexture.create_from_image(Image.create_from_data(fine, fine, false, Image.FORMAT_R8, _footprints(isle, fine, first))),
		"corner": isle.corner, "spacing": isle.cell, "columns": float(side)
	}

## Nothing grows under stones, boards and walls that touch the ground.
func _footprints(isle: SkyIsle, side: int, first: int) -> PackedByteArray:
	var free := PackedByteArray()
	free.resize(side * side)
	free.fill(255)
	var step := (isle.columns - 1) * isle.cell / side
	for index in range(first, WorldKit.footprints.size()):
		var print: Array = WorldKit.footprints[index]
		var frame: Transform3D = print[0]
		var size: Vector3 = print[1]
		var place := Vector2(frame.origin.x, frame.origin.z)
		if isle.margin(place) < -2.0:
			continue
		var reach := absf(frame.basis.x.y) * size.x + absf(frame.basis.y.y) * size.y + absf(frame.basis.z.y) * size.z
		if frame.origin.y - reach * 0.5 > ValleyGround.height_on(isle, place.x, place.y) + 0.32:
			continue
		var across := Vector2(frame.basis.x.x, frame.basis.x.z)
		var along := Vector2(frame.basis.z.x, frame.basis.z.z)
		var wide := size.x
		var long := size.z
		# Of a leaning or lying beam the two sides that show from above count.
		if absf(frame.basis.y.y) < 0.7:
			if absf(frame.basis.x.y) > absf(frame.basis.z.y):
				across = Vector2(frame.basis.y.x, frame.basis.y.z)
				wide = size.y
			else:
				along = Vector2(frame.basis.y.x, frame.basis.y.z)
				long = size.y
		across = across.normalized()
		along = Vector2(-across.y, across.x) if along.length() < 0.1 else along.normalized()
		var half := Vector2(wide, long) * 0.5 + Vector2.ONE * 0.10
		var bounds := across.abs() * half.x + along.abs() * half.y
		var from := ((place - bounds - isle.corner) / step).floor()
		var to := ((place + bounds - isle.corner) / step).ceil()
		for row in range(maxi(0, int(from.y)), mini(side, int(to.y) + 1)):
			for column in range(maxi(0, int(from.x)), mini(side, int(to.x) + 1)):
				var offset := isle.corner + Vector2(column + 0.5, row + 0.5) * step - place
				if absf(offset.dot(across)) < half.x and absf(offset.dot(along)) < half.y:
					free[row * side + column] = 0
	return free
