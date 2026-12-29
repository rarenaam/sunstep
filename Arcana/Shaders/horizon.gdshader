shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, blend_mix;
#define OCCULT
#include "res://Arcana/Shaders/volume.gdshaderinc"
