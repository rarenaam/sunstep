shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// What is behind the gate: no land and no sky. After a while it looks back.

uniform float presence : hint_range(0.0, 1.0) = 1.0;
uniform float watch : hint_range(0.0, 1.0) = 0.0;
// Where it looks, from -1 to 1.
uniform vec2 gaze = vec2(0.0);

float chance(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.55);
}

float smoke(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance(i), chance(i + vec2(1.0, 0.0)), f.x), mix(chance(i + vec2(0.0, 1.0)), chance(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float turn = atan(q.y, q.x);
	float veil = smoke(vec2(turn * 2.5 + r * 5.0 - TIME * 0.25, r * 6.0 + TIME * 0.35)) * 0.6 + smoke(vec2(turn * 5.0 - TIME * 0.2, r * 11.0 - TIME * 0.5)) * 0.4;
	float rim = smoothstep(0.55, 1.0, r);
	vec3 color = vec3(0.004, 0.002, 0.010) + vec3(0.26, 0.10, 0.62) * rim * (0.35 + veil) + vec3(0.55, 0.38, 1.0) * smoothstep(0.90, 1.0, r) * 0.8;
	// The eye: a slit that opens, far away behind the dark.
	vec2 e = q - gaze * 0.16;
	float open = 0.27 * watch * (1.0 - e.x * e.x / 0.30);
	float lid = 1.0 - smoothstep(-0.02, 0.02, abs(e.y) - open);
	vec2 p = q - gaze * 0.21;
	float iris = smoothstep(0.25, 0.19, length(p)) * smoothstep(0.050, 0.080, length(p * vec2(1.8, 0.75)));
	float rays = 0.62 + 0.38 * sin(atan(p.y, p.x) * 21.0 + smoke(p * 9.0) * 4.0);
	color += (vec3(0.34, 0.16, 0.80) * iris * rays + vec3(0.05, 0.03, 0.11)) * lid * step(0.01, watch);
	color += vec3(0.30, 0.16, 0.70) * exp(-abs(abs(e.y) - open) * 60.0) * smoothstep(0.55, 0.30, abs(e.x)) * watch * 0.5;
	ALBEDO = color;
	ALPHA = (1.0 - smoothstep(0.985, 1.0, r)) * presence;
}
