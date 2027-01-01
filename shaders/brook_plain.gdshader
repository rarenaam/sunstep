shader_type spatial;
render_mode diffuse_burley, cull_disabled, specular_schlick_ggx, depth_draw_always;
// Without a look at what is behind the water.
#include "res://shaders/water.gdshaderinc"
#include "res://shaders/water_fragment.gdshaderinc"
