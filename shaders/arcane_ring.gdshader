shader_type canvas_item;
render_mode blend_add, unshaded;
// Rings of runes that turn behind an icon, violet with a little of the blue.

uniform sampler2D runes : filter_linear_mipmap;
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float strength = 1.0;

float ring(vec2 p, float radius, float wide) {
	return smoothstep(wide, 0.0, abs(length(p) - radius));
}

float signs(vec2 p, float radius, float tall, float count, float spin, float first) {
	float turn = fract(atan(p.y, p.x) / TAU + spin);
	float slot = turn * count;
	vec2 uv = vec2((fract(slot) - 0.5) * (TAU * radius / count) / tall + 0.5, 0.5 - (length(p) - radius) / tall);
	if (uv.x < 0.02 || uv.x > 0.98 || uv.y < 0.02 || uv.y > 0.98) {
		return 0.0;
	}
	float index = floor(mod(floor(slot) * 5.0 + first, 16.0));
	return textureLod(runes, (vec2(mod(index, 4.0), floor(index * 0.25)) + uv) * 0.25, 2.0).r;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float grow = 0.6 + 0.4 * open;
	vec2 q = p / grow;
	float turn = atan(q.y, q.x) / TAU + 0.5;
	float drawn = smoothstep(turn - 0.02, turn + 0.02, open * 1.05);
	vec3 violet = vec3(0.62, 0.36, 1.0);
	vec3 blue = vec3(0.30, 0.78, 1.0);
	float lines = ring(q, 0.93, 0.010) + ring(q, 0.71, 0.008) + ring(q, 0.66, 0.005) * 0.6;
	float letters = signs(q, 0.82, 0.155, 18.0, TIME * 0.012, 0.0);
	float dots = ring(q, 0.93, 0.03) * smoothstep(0.12, 0.0, abs(fract(turn * 6.0 - TIME * 0.05) - 0.5) - 0.44);
	float glow = exp(-abs(length(q) - 0.80) * 7.0) * 0.20 + exp(-length(q) * 2.6) * 0.30;
	vec3 rgb = violet * (lines * 0.8 + glow) + mix(violet, blue, 0.5 + 0.5 * sin(TIME * 0.7 + turn * TAU)) * (letters * 1.0 + dots);
	COLOR = vec4(rgb * drawn * strength * COLOR.a * smoothstep(1.0, 0.95, length(p)), 1.0);
}
