shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The light above a living well, on one quad that turns towards the camera.

uniform float life : hint_range(0.0, 1.0) = 1.0;
uniform float surge = 0.0;
uniform vec3 tint : source_color = vec3(0.22, 0.70, 1.0);

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 toward = (INV_VIEW_MATRIX[3].xyz - origin) * vec3(1.0, 0.0, 1.0);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), normalize(toward + vec3(0.0001, 0.0, 0.0))));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(origin + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0), 1.0);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float height = 1.0 - UV.y;
	float width = 0.30 + 0.16 * sin(height * 24.0 - TIME * 3.0) * 0.2 + surge * 0.5;
	float core = exp(-across * across / (width * width * 0.16));
	float halo = exp(-across * across / (width * width * 1.6)) * 0.34;
	float rise = 0.82 + 0.18 * sin(height * 60.0 - TIME * 7.0);
	ALBEDO = tint * (core * rise + halo) * (0.55 + surge);
	ALPHA = (1.0 - smoothstep(0.25, 1.0, height)) * smoothstep(0.0, 0.012, height) * life * (1.0 - smoothstep(0.86, 1.0, across));
}
