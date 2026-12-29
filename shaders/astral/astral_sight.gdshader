shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// How the world looks from inside the Astral Form: clear in the middle, with
// blue and violet light that drifts along the edges.

uniform float strength = 0.0;
// Runs from 0 to 1 when the form begins.
uniform float burst = 1.0;

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), f.x), mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p * vec2(0.80, 0.92));
	float turn = atan(p.y, p.x);
	float drift = soft(vec2(turn * 2.2, away * 3.0 - TIME * 0.7)) * 0.6 + soft(vec2(turn * 5.0 + 4.0, away * 6.0 - TIME * 1.3)) * 0.4;
	float edge = smoothstep(0.62, 1.22, away + (drift - 0.5) * 0.30);
	vec3 tint = mix(vec3(0.16, 0.50, 1.0), vec3(0.46, 0.22, 1.0), drift);
	float ring = exp(-pow((away - burst * 1.6) * 11.0, 2.0)) * (1.0 - burst);
	vec3 light = tint * edge * 0.38 * strength + vec3(0.45, 0.82, 1.0) * ring * 0.22;
	COLOR = vec4(light, edge * 0.30 * strength);
}
