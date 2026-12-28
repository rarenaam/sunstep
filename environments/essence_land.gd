class_name EssenceLand
extends RefCounted
## The materials of land that lives off a well of Essence. Everything shares one
## number: how far from the well the land still has its colors.

const FAR := 60.0

var living := FAR
var ground := ShaderMaterial.new()
var stone := ShaderMaterial.new()
var water := ShaderMaterial.new()
var fall := ShaderMaterial.new()
var _plants := {}

func _init(well: Vector2) -> void:
	ground.shader = preload("res://shaders/ground.gdshader")
	stone.shader = preload("res://shaders/living_stone.gdshader")
	water.shader = preload("res://shaders/brook.gdshader")
	fall.shader = preload("res://shaders/waterfall.gdshader")
	for finish in [ground, stone, water, fall]:
		finish.set_shader_parameter("well", well)
	spread(living)

## Plants sway more with a larger amplitude. Trunks and rocks have none.
func plant(amplitude: float) -> ShaderMaterial:
	if not _plants.has(amplitude):
		var finish := ShaderMaterial.new()
		finish.shader = preload("res://shaders/foliage.gdshader")
		finish.set_shader_parameter("amplitude", amplitude)
		finish.set_shader_parameter("well", ground.get_shader_parameter("well"))
		finish.set_shader_parameter("living", living)
		_plants[amplitude] = finish
	return _plants[amplitude]

func spread(radius: float) -> void:
	living = radius
	for finish: ShaderMaterial in [ground, stone, water, fall] + _plants.values():
		finish.set_shader_parameter("living", radius)
