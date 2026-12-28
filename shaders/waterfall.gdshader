shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
#include "res://shaders/essence_land.gdshaderinc"

uniform vec3 deep_tint : source_color = vec3(0.30, 0.68, 0.79);
uniform vec3 body_tint : source_color = vec3(0.55, 0.85, 0.91);
uniform vec3 foam_tint : source_color = vec3(0.96, 1.0, 1.0);
varying float vanish;
varying float dry;

float seed(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(seed(i), seed(i + vec2(1, 0)), f.x),
		mix(seed(i + vec2(0, 1)), seed(i + vec2(1)), f.x), f.y);
}

void vertex() {
	vanish = COLOR.a;
	dry = living < 9000.0 ? essence_lost((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, 0.0) : 0.0;
}

void fragment() {
	// UV is meters across and seconds since the lip.
	float fall = (UV.y - TIME) * 2.6;
	float strands = noise2(vec2(UV.x * 2.1, fall)) * 0.62 + noise2(vec2(UV.x * 5.3 + 7.0, fall * 1.7)) * 0.38;
	vec3 tint = mix(deep_tint, body_tint, smoothstep(0.30, 0.38, strands));
	tint = mix(tint, foam_tint, smoothstep(0.55, 0.62, strands + UV2.y * 0.12));
	float lip = 1.0 - smoothstep(0.10, 0.22, UV.y + strands * 0.12);
	tint = mix(tint, foam_tint, lip * 0.75);
	float side = 1.0 - abs(UV2.x * 2.0 - 1.0);
	float ragged = smoothstep(0.02, 0.10, side - strands * 0.16 * smoothstep(0.0, 0.4, UV.y));
	float ending = 1.0 - smoothstep(0.52, 0.98, UV2.y + (strands - 0.5) * 0.30);
	ALBEDO = tint;
	ALPHA = 0.94 * ragged * mix(1.0, ending, vanish) * (1.0 - dry);
}
