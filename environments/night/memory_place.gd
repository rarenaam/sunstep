class_name MemoryPlace
extends Node3D
## A place in Willow Run where something happened that night. Whoever raises
## Owen's lantern here can walk on what is only remembered, up to a splinter of
## blue stone, and then sees what the stone saw.

signal raised(place: MemoryPlace)
## The light went out, before or after somebody got there.
signal lapsed(place: MemoryPlace)
signal taken(place: MemoryPlace)

const SECONDS := 50.0
## Seconds that the stones stay for the way back.
const AFTER := 45.0
const WARNING := 7.0
const LIGHT := Color("#79c6ff")

## Per place: where the lantern is raised, the stones to a splinter as x, height
## in the world, z and size, and what there is to see from the last one.
const PLACES := {
	"vi_birds": {"title": "Where the birds went over", "at": Vector2(-46.8, -54.2), "echo": "truth_open", "old": "owen_birds", "seconds": 10.4,
		"stones": [Vector4(-46.4, 9.0, -60.0, 1.9), Vector4(-45.0, 9.6, -64.1, 1.8), Vector4(-42.6, 10.3, -67.6, 1.8), Vector4(-41.8, 11.1, -71.8, 1.8), Vector4(-43.4, 11.9, -75.8, 1.8), Vector4(-44.4, 12.7, -80.4, 3.2)],
		"words": [[0.4, "That morning every bird left at once.", 2.8], [3.5, "North, against the wind, the way water runs to a hole.", 3.1], [6.9, "Something was open there, long before anybody came to help.", 3.2]]},
	"vi_seam": {"title": "Where the road went on", "at": Vector2(-11.8, 30.0), "echo": "truth_cut", "old": "owen_crack", "seconds": 10.8,
		"stones": [Vector4(-11.8, -0.52, 35.0, 3.4), Vector4(-11.1, -0.4, 40.5, 3.0), Vector4(-9.4, -0.1, 45.9, 3.0), Vector4(-9.0, 0.3, 51.5, 3.0), Vector4(-10.8, 0.7, 57.4, 4.0)],
		"words": [[0.4, "There was a road here. It went all the way to the sea.", 3.0], [3.8, "It did not crumble. Somebody cut it, in one line.", 3.0], [7.2, "With light. The same blue as the light in your neck.", 3.2]]},
	"vi_order": {"title": "What the mill saw", "at": Vector2(-0.4, -15.0), "echo": "truth_order", "old": "owen_north", "seconds": 11.0,
		"stones": [Vector4(-0.4, 1.7, -18.0, 1.5), Vector4(0.65, 2.7, -20.55, 1.5), Vector4(3.2, 3.7, -21.6, 1.5), Vector4(5.75, 4.7, -20.55, 1.5), Vector4(6.8, 5.7, -18.0, 1.5), Vector4(3.5, 6.75, -18.2, 2.6)],
		"words": [[0.6, "First there was a light in the north.", 2.7], [4.0, "Then the ground went.", 2.6], [7.3, "And only after that, the Hollow.", 3.2]]},
	"vi_count": {"title": "Where they came down", "at": Vector2(-12.6, 9.4), "echo": "truth_seven", "old": "owen_lights", "seconds": 13.6,
		"stones": [Vector4(-13.0, 1.25, 5.6, 1.6), Vector4(-12.6, 2.2, 2.2, 1.6), Vector4(-10.0, 3.15, -0.6, 1.6), Vector4(-6.6, 4.1, -0.9, 1.6), Vector4(-3.8, 5.05, 1.0, 1.6), Vector4(-2.4, 6.0, 4.2, 1.6), Vector4(-4.4, 6.9, 7.6, 2.8)],
		"words": [[0.4, "They came down in a row. Count them.", 2.8], [7.9, "And when it was over, they left.", 2.8]]}
}

var id := ""
var spec := {}
var target: InteractionTarget
var is_raised := false
var is_taken := false
var left := 0.0
## Something is played here right now.
var showing := false
var _runner: Node3D
var _stones: Array[MeshInstance3D] = []
var _finishes: Array[ShaderMaterial] = []
var _bodies: Array[StaticBody3D] = []
var _splinter: Node3D
var _spark: Node3D
var _stage: Node3D
var _actors := {}
var _age := 0.0
var _clock := 0.0
var _goodbye := 0.0

static func make(which: String, runner: Node3D) -> MemoryPlace:
	var place := MemoryPlace.new()
	place.id = which
	place.name = which
	place.spec = PLACES[which]
	place._runner = runner
	return place

func _ready() -> void:
	target = preload("res://scenes/interaction_target.tscn").instantiate() as InteractionTarget
	target.title = spec.title
	target.speaker = "Owen's lantern"
	target.prompt = "Raise the lantern"
	target.accent = MarkEmblem.LINE
	target.reach = 2.3
	add_child(target)
	target.position = ground(0.9)
	target.enabled = false
	# A flame that burns where nobody lit one.
	_spark = Node3D.new()
	_spark.position = ground(1.15)
	add_child(_spark)
	var flame := MeshInstance3D.new()
	var core := SphereMesh.new()
	core.radius = 0.045
	core.height = 0.17
	core.radial_segments = 10
	core.rings = 6
	flame.mesh = core
	flame.material_override = HeldThings.glow(HeldThings.BLUE)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spark.add_child(flame)
	Lamplight.hang(_spark, Vector3.ZERO, 0.9, 4.5, 0.20, HeldThings.BLUE).by_day = true
	_spark.hide()

func ground(height := 0.0) -> Vector3:
	return ExpansionLayout.ground(spec.at, height)

## Where the splinter is, or the flame that marks the place.
func goal() -> Vector3:
	return top() + Vector3.UP * 1.4 if is_raised and not is_taken else ground(1.9)

func top() -> Vector3:
	var last: Vector4 = spec.stones[-1]
	return Vector3(last.x, last.y, last.z)

## From 0 far away to 1 beside it.
func nearness() -> float:
	return 1.0 - smoothstep(4.0, 24.0, _runner.global_position.distance_to(ground()))

func offer(on: bool) -> void:
	target.enabled = on and not is_raised
	_spark.visible = on and not is_raised

func raise() -> void:
	if is_raised:
		return
	if _stones.is_empty():
		_build()
	is_raised = true
	is_taken = false
	left = SECONDS
	_age = 0.0
	offer(false)
	_splinter.visible = true
	for body in _bodies:
		body.collision_layer = 1
	raised.emit(self)

## Whoever stands on the last stone sees what it saw.
func see() -> void:
	if is_taken:
		return
	is_taken = true
	_splinter.visible = false
	taken.emit(self)

## The stones go back to being remembered by nobody.
func lower() -> void:
	is_raised = false
	left = 0.0
	for i in _stones.size():
		_bodies[i].collision_layer = 0
	if _splinter != null:
		_splinter.visible = false
	_goodbye = 1.0

func _build() -> void:
	for spot: Vector4 in spec.stones:
		var size := Vector3(spot.w, 0.30, spot.w)
		var stone := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = size
		stone.mesh = box
		stone.position = Vector3(spot.x, spot.y - 0.15, spot.z)
		stone.rotation.y = 0.05 * sin(spot.x * 3.0)
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://shaders/ghost_stone.gdshader")
		finish.set_shader_parameter("half_size", size * 0.5)
		stone.material_override = finish
		stone.hide()
		add_child(stone)
		var shape := BoxShape3D.new()
		shape.size = size
		_bodies.append(WorldKit.collider(stone, shape, Vector3.ZERO, 0))
		_stones.append(stone)
		_finishes.append(finish)
	_splinter = Node3D.new()
	add_child(_splinter)
	_splinter.position = top() + Vector3.UP * 1.05
	var gem := MeshInstance3D.new()
	gem.mesh = OldRoute._gem(Vector3(0.10, 0.30, 0.10))
	gem.material_override = HeldThings.glow(OldRoute.LIVING)
	gem.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_splinter.add_child(gem)
	Lamplight.hang(_splinter, Vector3.ZERO, 1.4, 6.0, 0.32, OldRoute.LIVING).by_day = true

func _process(delta: float) -> void:
	_clock += delta
	if _spark.visible:
		_spark.position.y = ground(1.15).y + sin(_clock * 1.7) * 0.05
		_spark.scale = Vector3.ONE * (1.0 + 0.10 * sin(_clock * 6.1) * sin(_clock * 3.7))
	if not is_raised:
		if _goodbye > 0.0:
			_goodbye = maxf(0.0, _goodbye - delta * 1.6)
			_show_stones(_goodbye)
		return
	_age += delta
	if not showing:
		left -= delta
	var share := 1.0
	if left < WARNING:
		# It tells you before it goes.
		share = 0.35 + 0.65 * (0.5 + 0.5 * sin(_clock * lerpf(16.0, 7.0, left / WARNING)))
	_show_stones(share)
	_splinter.rotation.y += delta * 1.3
	_splinter.position.y = top().y + 1.05 + sin(_clock * 1.9) * 0.06
	if not is_taken and not showing and _runner.global_position.distance_to(top()) < spec.stones[-1].w * 0.5 + 0.35:
		see()
	elif left <= 0.0:
		lower()
		lapsed.emit(self)

func _show_stones(share: float) -> void:
	for i in _stones.size():
		var here := smoothstep(0.0, 0.45, _age - i * 0.14) * share
		_stones[i].visible = here > 0.01
		_finishes[i].set_shader_parameter("presence", here)

# --- What the stone saw ---

## Something to look at, at time `t`. The camera is up to TruthJourney.
func play(t: float) -> void:
	if _stage == null:
		_stage = Node3D.new()
		add_child(_stage)
		call("_set_%s" % id)
	_stage.show()
	call("_play_%s" % id, t)

func stop_playing() -> void:
	if _stage != null:
		_stage.queue_free()
		_stage = null
		_actors.clear()

## The picture that goes with it: from where, to where, and how wide.
func shot(t: float) -> Array:
	var from := top()
	match id:
		"vi_birds":
			var up := smoothstep(0.0, 9.0, t)
			return [from + Vector3(2.6, 2.1, 6.6 - 1.0 * up), from + Vector3(1.0, 5.0 + 4.0 * up, -40.0), 58.0]
		"vi_seam":
			var side := smoothstep(0.0, 10.0, t)
			return [from + Vector3(-4.2 + 1.2 * side, 5.4, 9.0), Vector3(-8.0, -1.0, 33.0), 56.0]
		"vi_order":
			# Up, until the whole north can be seen over the edge of the highland.
			var up := smoothstep(0.6, 4.4, t)
			return [from + Vector3(-2.8 - 0.6 * up, 2.4 + 15.5 * up, 6.4 + 3.0 * up), from + Vector3(1.5 - 2.0 * up, 5.5 + 8.5 * up, -40.0 - 40.0 * up), 56.0]
	var rise := smoothstep(0.0, 3.0, t)
	return [from + Vector3(3.4, 1.5, 6.8), from + Vector3(-1.0, 7.0 + 3.0 * rise, -26.0), 58.0]

func _glow_ball(size: float, tone := LIGHT) -> MeshInstance3D:
	var ball := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = size
	shape.height = size * 2.0
	shape.radial_segments = 12
	shape.rings = 6
	ball.mesh = shape
	var finish := HeldThings.glow(tone)
	finish.disable_fog = true
	ball.material_override = finish
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(ball)
	return ball

## Light that falls, or a tall light that stands still.
func _beam(size: Vector2, standing := false) -> MeshInstance3D:
	var streak := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = size
	sheet.center_offset = Vector3(0, size.y * 0.5, 0)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/falling_light.gdshader")
	finish.set_shader_parameter("soft", 1.0 if standing else 0.0)
	sheet.material = finish
	streak.mesh = sheet
	streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streak.extra_cull_margin = size.x
	_stage.add_child(streak)
	return streak

func _ghost_block(at: Vector3, size: Vector3) -> MeshInstance3D:
	var block := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	block.mesh = box
	block.position = at
	block.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/ghost_stone.gdshader")
	finish.set_shader_parameter("half_size", size * 0.5)
	block.material_override = finish
	_stage.add_child(block)
	return block

func _curtain(at: Vector3, size: Vector2) -> MeshInstance3D:
	var curtain := MeshInstance3D.new()
	var sheet := QuadMesh.new()
	sheet.size = size
	sheet.center_offset = Vector3(0, size.y * 0.5, 0)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/cut_line.gdshader")
	sheet.material = finish
	curtain.mesh = sheet
	curtain.position = at
	curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stage.add_child(curtain)
	return curtain

func _set_vi_birds() -> void:
	var wing := SurfaceTool.new()
	wing.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for corner: Vector3 in [Vector3(0, 0, -0.16), Vector3(side * 0.62, 0, 0.06), Vector3(0, 0, 0.13)]:
			wing.add_vertex(corner)
	for corner: Vector3 in [Vector3(-0.05, 0, 0.0), Vector3(0.05, 0, 0.0), Vector3(0, 0, 0.42)]:
		wing.add_vertex(corner)
	var finish := ShaderMaterial.new()
	finish.shader = preload("res://shaders/bird.gdshader")
	wing.set_material(finish)
	var flock := MultiMesh.new()
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.use_custom_data = true
	flock.mesh = wing.commit()
	flock.instance_count = 90
	var display := MultiMeshInstance3D.new()
	display.multimesh = flock
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.extra_cull_margin = 80.0
	_stage.add_child(display)
	var luck := RandomNumberGenerator.new()
	luck.seed = 71
	for i in flock.instance_count:
		flock.set_instance_custom_data(i, Color(luck.randf(), luck.randf(), 0, 0))
	_actors.flock = flock
	_actors.hole = top() + Vector3(4.0, 13.0, -150.0)
	_actors.glow = _beam(Vector2(24.0, 78.0), true)
	_actors.glow.position = _actors.hole + Vector3.DOWN * 39.0

func _play_vi_birds(t: float) -> void:
	var flock: MultiMesh = _actors.flock
	var hole: Vector3 = _actors.hole
	var luck := RandomNumberGenerator.new()
	luck.seed = 72
	for i in flock.instance_count:
		var start := top() + Vector3(luck.randf_range(-17.0, 17.0), luck.randf_range(3.5, 13.0), luck.randf_range(8.0, 62.0))
		var pace := luck.randf_range(13.0, 17.0)
		var share := clampf(maxf(0.0, t - 0.2) * pace / start.distance_to(hole), 0.0, 1.0)
		var at := start.lerp(hole, share)
		# They come together on the way, like water in a drain.
		var turn := share * share * 5.0 + i
		at += Vector3(cos(turn), sin(turn) * 0.5, 0.0) * 3.4 * share * (1.0 - share) * 2.0
		at.y += sin(t * 2.0 + i) * 0.25
		var size := 1.0 - smoothstep(0.9, 1.0, share)
		flock.set_instance_transform(i, Transform3D(Basis.looking_at(hole - at if share < 0.99 else Vector3.FORWARD).scaled(Vector3.ONE * maxf(size, 0.001) * 1.25), at))
	var open := smoothstep(4.8, 8.0, t)
	(_actors.glow as Node3D).visible = open > 0.0
	((_actors.glow as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("tone", Vector3(0.48, 0.78, 1.0) * open * 0.8)

func _set_vi_seam() -> void:
	_actors.line = _curtain(Vector3(-8.0, -1.1, 33.6), Vector2(74.0, 13.0))
	_actors.land = []
	for part: Array in [[Vector3(-29.0, -2.0, 45.0), Vector3(30.0, 3.4, 21.0)], [Vector3(10.0, -2.0, 45.6), Vector3(31.0, 3.4, 22.0)], [Vector3(-33.0, -2.2, 68.0), Vector3(26.0, 3.4, 21.0)], [Vector3(15.0, -2.0, 69.0), Vector3(32.0, 3.4, 22.0)]]:
		_actors.land.append(_ghost_block(part[0], part[1]))

func _play_vi_seam(t: float) -> void:
	var drawn := smoothstep(3.6, 5.4, t)
	var line: MeshInstance3D = _actors.line
	line.visible = drawn > 0.0
	line.scale.x = maxf(drawn, 0.001)
	line.position.x = lerpf(-45.0, -8.0, drawn)
	(line.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("power", 1.1)
	for i: int in _actors.land.size():
		var block: MeshInstance3D = _actors.land[i]
		var fall := maxf(0.0, t - 5.6 - i * 0.35)
		if not block.has_meta(&"home"):
			block.set_meta(&"home", block.position)
		block.position = block.get_meta(&"home") + Vector3.DOWN * fall * fall * 2.4
		block.rotation = Vector3(0.03, 0.0, 0.05 * (1 if i % 2 == 0 else -1)) * fall
		(block.material_override as ShaderMaterial).set_shader_parameter("presence", smoothstep(0.0, 1.2, t) * (1.0 - smoothstep(2.6, 4.4, fall)) * 0.75)

func _set_vi_order() -> void:
	_actors.light = _beam(Vector2(12.0, 110.0), true)
	_actors.light.position = Vector3(0.0, -25.0, -170.0)
	_actors.star = _glow_ball(2.4)
	_actors.star.position = Vector3(0.0, 30.0, -170.0)
	_actors.land = []
	for i in 9:
		_actors.land.append(_ghost_block(Vector3((i % 3 - 1) * 33.0 + 3.0, 17.5 - 1.5 * (i % 2), -88.0 - (i / 3) * 23.0), Vector3(31.0, 4.0, 21.0)))
	_actors.hollow = []
	for i in 9:
		var one := HollowCreature.make(HollowCreature.Kind.GAZER if i != 4 else HollowCreature.Kind.HERALD)
		_stage.add_child(one)
		one.scale = Vector3.ONE * 3.2
		one.hide()
		_actors.hollow.append(one)

func _play_vi_order(t: float) -> void:
	var light := smoothstep(0.4, 1.8, t)
	(_actors.star as Node3D).scale = Vector3.ONE * maxf(light * (1.0 + 0.08 * sin(t * 9.0)), 0.001)
	((_actors.light as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("tone", Vector3(0.48, 0.78, 1.0) * light)
	for i: int in _actors.land.size():
		var block: MeshInstance3D = _actors.land[i]
		if not block.has_meta(&"home"):
			block.set_meta(&"home", block.position)
		var fall := maxf(0.0, t - 4.0 - (i / 3) * 0.5 - (i % 3) * 0.18)
		block.position = block.get_meta(&"home") + Vector3.DOWN * fall * fall * 4.2
		block.rotation = Vector3(0.04 * ((i % 3) - 1), 0.0, 0.05 * (1 if i % 2 == 0 else -1)) * fall
		(block.material_override as ShaderMaterial).set_shader_parameter("presence", smoothstep(0.0, 1.0, t) * (1.0 - smoothstep(2.2, 3.4, fall)) * 0.85)
	for i: int in _actors.hollow.size():
		var one: HollowCreature = _actors.hollow[i]
		var here := smoothstep(7.0 + i * 0.12, 8.4 + i * 0.12, t)
		one.visible = here > 0.0
		one.position = Vector3((i - 4) * 7.0 + sin(t + i) * 1.5, lerpf(48.0, 23.0 + (i % 3) * 5.0, here), -72.0 - (i * 37 % 26))
		if one.visible:
			one.advance(0.016, 0.0, one.global_position)

func _set_vi_count() -> void:
	_actors.lights = []
	_actors.tails = []
	for i in 7:
		_actors.lights.append(_glow_ball(0.55))
		_actors.tails.append(_beam(Vector2(1.7, 17.0)))

## Seven come down, one after the other. Six go up.
func _play_vi_count(t: float) -> void:
	for i in 7:
		var ball: MeshInstance3D = _actors.lights[i]
		var tail: MeshInstance3D = _actors.tails[i]
		var foot := Vector3(-21.5 + i * 5.2, 21.0 + 0.7 * (i % 2), -42.0 - absf(i - 3.0) * 1.5)
		var down := smoothstep(0.0, 1.0, clampf((t - 1.0 - i * 0.62) / 1.3, 0.0, 1.0))
		# The third one from the right stays.
		var turn := i if i < 4 else i - 1
		var up := 0.0 if i == 4 else clampf((t - 8.4 - turn * 0.5) / 1.4, 0.0, 1.0)
		up *= up
		ball.visible = down > 0.0 and up < 1.0
		ball.position = foot + Vector3.UP * (46.0 * (1.0 - down) + 60.0 * up)
		if i == 4 and t > 8.0:
			# It does not go up. It goes out.
			ball.scale = Vector3.ONE * maxf(0.001, 1.0 - smoothstep(8.0, 9.6, t))
		else:
			ball.scale = Vector3.ONE
		tail.visible = ball.visible and ball.scale.x > 0.5
		tail.position = ball.position
		# Long on the way, short where somebody waits.
		tail.scale.y = -1.0 if up > 0.0 else 1.0 - 0.72 * smoothstep(0.75, 1.0, down)
