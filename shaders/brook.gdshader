shader_type spatial;
render_mode diffuse_burley, cull_disabled, specular_schlick_ggx, depth_draw_always;
#define CLEAR_WATER
#include "res://shaders/water.gdshaderinc"
#include "res://shaders/water_fragment.gdshaderinc"
