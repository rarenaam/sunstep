shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Smoke rising from a dark crystal. One quad that turns towards the camera.

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform vec3 dark : source_color = vec3(0.16, 0.10, 0.26);
uniform vec3 lit : source_color = vec3(0.70, 0.36, 1.0);

float grain(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float mist(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(grain(i), grain(i + vec2(1, 0)), f.x), mix(grain(i + vec2(0, 1)), grain(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 toward = (INV_VIEW_MATRIX[3].xyz - origin) * vec3(1.0, 0.0, 1.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), normalize(toward + vec3(0.0001, 0.0, 0.0))));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(origin + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0), 1.0);
}

void fragment() {
	float height = 1.0 - UV.y;
	float lean = sin(height * 5.0 - TIME * 0.9) * 0.10 + sin(height * 11.0 - TIME * 1.7) * 0.045;
	float across = abs((UV.x - 0.5) * 2.0 - lean * 2.0 * height);
	float width = mix(0.20, 0.74, pow(height, 0.6));
	float body = 1.0 - smoothstep(0.0, width, across);
	float curl = mist(vec2(UV.x * 5.0 + lean * 4.0, height * 11.0 - TIME * 1.1)) * 0.65
		+ mist(vec2(UV.x * 11.0, height * 23.0 - TIME * 2.0)) * 0.35;
	float thread = 1.0 - smoothstep(0.0, 0.10, abs(curl - 0.5));
	ALBEDO = mix(dark, lit, thread * (1.0 - height * 0.6));
	ALPHA = clamp(body * smoothstep(0.22, 0.66, curl + 0.14) * (1.0 - smoothstep(0.25, 1.0, height)), 0.0, 1.0)
		* smoothstep(0.0, 0.05, height) * 1.15 * strength;
}
