class_name SunShafts
extends MeshInstance3D
## Imitated shafts of light: one sheet over the whole picture that brightens the
## air between things in front of the sun. The Compatibility renderer has no
## volumetric fog.

const SHAFTS := preload("res://shaders/sun_shafts.gdshader")

func _init() -> void:
	name = "Sun shafts"
	var sheet := QuadMesh.new()
	sheet.size = Vector2.ONE
	mesh = sheet
	material_override = ShaderMaterial.new()
	(material_override as ShaderMaterial).shader = SHAFTS
	# After everything else that can be seen through.
	material_override.render_priority = 100
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ignore_occlusion_culling = true
	custom_aabb = AABB(Vector3.ONE * -4000.0, Vector3.ONE * 8000.0)

## How many looks it takes per point. None switches it off.
func set_steps(steps: int) -> void:
	visible = steps > 0
	(material_override as ShaderMaterial).set_shader_parameter("steps", maxi(steps, 1))
