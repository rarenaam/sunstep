shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;

uniform sampler2D billows : filter_linear_mipmap, repeat_enable;
uniform vec2 center;
uniform float radius = 860.0;
uniform vec3 lit : source_color = vec3(1.0, 0.985, 0.955);
uniform vec3 middle : source_color = vec3(0.90, 0.935, 0.985);
uniform vec3 shade : source_color = vec3(0.755, 0.835, 0.955);
uniform vec3 horizon : source_color = vec3(0.80, 0.905, 0.955);
// How far the Null has dimmed the day, from 0 to 1. The horizon matches the sky.
uniform float gloom : hint_range(0.0, 1.0) = 0.0;
uniform vec3 null_horizon : source_color = vec3(0.56, 0.50, 0.68);
varying vec2 plan;

float height_at(vec2 p) {
	return textureLod(billows, p * 0.0046 + vec2(TIME * 0.0006, 0.0), 0.0).r * 0.72
		+ textureLod(billows, p * 0.0131 - vec2(0.0, TIME * 0.0011), 0.0).r * 0.28;
}

void vertex() {
	plan = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += (height_at(plan) - 0.5) * 17.0;
}

void fragment() {
	vec2 wide = plan * 0.0046 + vec2(TIME * 0.0006, 0.0);
	vec2 fine = plan * 0.0131 - vec2(0.0, TIME * 0.0011);
	float h = texture(billows, wide).r * 0.72 + texture(billows, fine).r * 0.28;
	// Compare with the height towards the sun for soft, painted light.
	float ahead = texture(billows, wide + vec2(0.018, 0.022)).r * 0.72 + texture(billows, fine + vec2(0.03, 0.036)).r * 0.28;
	float light = 0.5 + (h - ahead) * 2.4 + (h - 0.5) * 1.5;
	vec3 tint = mix(shade, middle, smoothstep(0.10, 0.46, light));
	tint = mix(tint, lit, smoothstep(0.48, 0.74, light));
	float away = distance(plan, center) / radius;
	tint = mix(tint, tint * vec3(0.42, 0.36, 0.56), gloom);
	ALBEDO = mix(tint, mix(horizon, null_horizon, gloom), smoothstep(0.12, 0.80, away));
}
