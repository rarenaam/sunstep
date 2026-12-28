class_name Lamplight
extends OmniLight3D
## A burning lamp: light on everything around it and a soft glow in the air.
## All lamps follow the mood of the place (see SkyMood).

const HALO := preload("res://shaders/lamp_halo.gdshader")
const FLAME := Color("#ffa24a")
const GROUP := &"lamps"

static var _halo: QuadMesh
var strength := 1.0
## Lamps in the open burn brighter at dusk. Essence always gives light.
var by_day := false

## Beams show below a lantern with a roof on it.
static func hang(parent: Node3D, at: Vector3, power: float, reach: float, glow := 1.0, tone := FLAME) -> Lamplight:
	var lamp := Lamplight.new()
	lamp.name = "Lamplight"
	lamp.strength = power
	lamp.position = at
	lamp.light_color = tone
	lamp.light_energy = power
	lamp.light_specular = 1.6
	lamp.omni_range = reach
	lamp.omni_attenuation = 1.25
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 55.0
	lamp.distance_fade_length = 15.0
	lamp.add_to_group(GROUP)
	parent.add_child(lamp)
	if glow > 0.0:
		if _halo == null:
			_halo = QuadMesh.new()
			_halo.material = ShaderMaterial.new()
			(_halo.material as ShaderMaterial).shader = HALO
		var halo := MeshInstance3D.new()
		halo.mesh = _halo
		halo.scale = Vector3.ONE * glow * 4.2
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.extra_cull_margin = 2.0
		halo.set_instance_shader_parameter(&"tone", tone)
		lamp.add_child(halo)
	return lamp

## Without shine a lamp keeps its glow but lights nothing, to save work.
func shine(on: bool) -> void:
	light_cull_mask = 0xFFFFF if on else 0

func burn(share: float) -> void:
	light_energy = strength * (1.0 if by_day else share)
	# A lamp without strength is only a glow, such as the one of a Trail Sun.
	visible = by_day or light_energy > 0.02
