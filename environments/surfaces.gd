class_name Surfaces
extends RefCounted
## What things are made of. The alpha of a tint carries the kind of surface, so a
## palette names color and material at once: Color("#765849", Surfaces.WOOD).
## Lightening or darkening a tint keeps its kind. A tint without one is paint.
## The numbers are the layers of craft_color and craft_relief.

const WOOD := 0.0 / 255.0
const STONE := 1.0 / 255.0
const PLASTER := 2.0 / 255.0
const TILE := 3.0 / 255.0
const CLOTH := 4.0 / 255.0
const METAL := 5.0 / 255.0
const MOSS := 6.0 / 255.0
const BARK := 7.0 / 255.0
const PAINT := 8.0 / 255.0
const CANOPY := 9.0 / 255.0
## Lit from within at night.
const GLASS := 14.0 / 255.0
const LAMP := 15.0 / 255.0

const CRAFTED := preload("res://shaders/crafted.gdshader")
const TEXTURES := {
	"craft_color": preload("res://assets/textures/craft_color.webp"),
	"craft_relief": preload("res://assets/textures/craft_relief.jpg"),
	"land_color": preload("res://assets/textures/land_color.webp"),
	"land_relief": preload("res://assets/textures/land_relief.jpg"),
	"runes": preload("res://assets/textures/runes.png"),
	"leaf_sheet": preload("res://assets/textures/leaves.webp"),
	"cloud_deck": preload("res://assets/textures/cloud_deck.png"),
	"cloud_heaps": preload("res://assets/textures/cloud_heaps.png"),
	"cloud_range": preload("res://assets/textures/cloud_range.png"),
	"sky_forms": preload("res://assets/textures/sky_forms.webp"),
	"water_relief": preload("res://assets/textures/water_relief.png")
}

static var _crafted: ShaderMaterial

## The one material behind everything that was built.
static func crafted() -> ShaderMaterial:
	if _crafted == null:
		_crafted = finish(CRAFTED)
	return _crafted

## The same for something that moves: its moss and wear stay on it instead of on
## the place where it is. `home` makes every piece look different.
static func loose(home: Vector3) -> ShaderMaterial:
	var material := finish(CRAFTED)
	material.set_shader_parameter("loose", true)
	material.set_shader_parameter("origin", home)
	return material

## A material with the textures its shader asks for.
static func finish(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	for uniform: Dictionary in shader.get_shader_uniform_list():
		if TEXTURES.has(uniform.name):
			material.set_shader_parameter(uniform.name, TEXTURES[uniform.name])
	return material

## Rain runs down these, whatever the shape of the piece. In the others the
## grain follows the longest side.
static func upright(tint: Color) -> bool:
	return tint.a8 in [1, 2, 6, 14, 15]
