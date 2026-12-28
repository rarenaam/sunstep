shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Puffs under running feet, in the light of the moment.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
varying vec2 seat;

void vertex() {
	seat = fract(MODEL_MATRIX[3].xz * 0.7);
	mat4 turned = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	float puff = texture(sky_forms, UV * 0.16 + seat).g;
	float solid = smoothstep(1.0, 0.1, length(UV * 2.0 - 1.0) + (0.5 - puff) * 0.7);
	ALBEDO = COLOR.rgb * vec3(0.78, 0.66, 0.54) * (shade_tint * 1.3 + sun_tint * 0.55);
	ALPHA = COLOR.a * solid * 0.8;
}
