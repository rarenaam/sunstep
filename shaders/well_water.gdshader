shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// Essence that wells up. Rings of light run outwards from the source.

uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float surge = 0.0;
uniform vec3 bright : source_color = vec3(0.78, 0.98, 1.0);
uniform vec3 clear_blue : source_color = vec3(0.16, 0.66, 1.0);
uniform vec3 deep : source_color = vec3(0.04, 0.22, 0.52);
uniform vec3 dull : source_color = vec3(0.17, 0.14, 0.24);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	if (away > 1.0) {
		discard;
	}
	float turn = atan(p.y, p.x);
	float wobble = sin(turn * 5.0 + TIME * 1.1) * 0.022 + sin(turn * 9.0 - TIME * 1.7) * 0.012;
	float rings = sin((away + wobble) * 21.0 - TIME * (2.2 + surge * 5.0));
	float line = smoothstep(0.62, 0.97, rings) * (1.0 - away * 0.45);
	vec3 water = mix(clear_blue, deep, smoothstep(0.05, 0.95, away));
	water = mix(water, bright, clamp(line * 0.72 + exp(-away * away * 9.0) * 0.85 + surge * 0.5, 0.0, 1.0));
	ALBEDO = mix(dull + 0.04 * line, water, smoothstep(0.0, 0.25, life) * (0.45 + 0.55 * life));
}
