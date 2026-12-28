class_name EssenceLand
extends RefCounted
## The materials of land that lives off a well of Essence. Everything shares one
## number: how far from the well the land still has its colors.

const FAR := 60.0

var living := FAR
var ground := Surfaces.finish(preload("res://shaders/ground.gdshader"))
var stone := Surfaces.finish(Surfaces.CRAFTED)
var water := Surfaces.finish(preload("res://shaders/brook.gdshader"))
var fall := Surfaces.finish(preload("res://shaders/waterfall.gdshader"))
var _plants := {}

func _init(well: Vector2) -> void:
	for finish in [ground, stone, water, fall]:
		finish.set_shader_parameter("well", well)
	spread(living)

## The same material, for plants that wither and recover with this land.
func plant(source: ShaderMaterial) -> ShaderMaterial:
	if not _plants.has(source):
		var finish := source.duplicate() as ShaderMaterial
		finish.set_shader_parameter("well", ground.get_shader_parameter("well"))
		finish.set_shader_parameter("living", living)
		_plants[source] = finish
	return _plants[source]

func spread(radius: float) -> void:
	living = radius
	for finish: ShaderMaterial in [ground, stone, water, fall] + _plants.values():
		finish.set_shader_parameter("living", radius)
