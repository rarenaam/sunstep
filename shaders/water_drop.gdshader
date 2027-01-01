shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// A drop that catches the light of the moment.

varying float high;

void vertex() {
	high = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	vec3 light = shade_tint * 1.5 + sun_tint * (0.55 + 0.7 * clamp(dot(NORMAL, (VIEW_MATRIX * vec4(sun_way, 0.0)).xyz), 0.0, 1.0));
	// Water is white first, and only then the color of the evening.
	light = mix(vec3(dot(light, vec3(0.3, 0.5, 0.2))) * 1.25, light, 0.45);
	ALBEDO = light * mix(vec3(0.62, 0.86, 0.94), vec3(1.0), rim) + vec3(0.04, 0.06, 0.07);
	ALPHA = COLOR.a * (0.55 + 0.4 * rim) * (1.0 - water_eye.x * step(water_eye.y, high));
}
