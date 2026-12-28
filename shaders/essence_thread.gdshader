shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// Essence on its way from the well into one of the Hollow. The Y axis of the
// node runs from one to the other. The sheet turns towards the camera.

uniform float strength = 1.0;
uniform float width = 0.3;
uniform vec3 tint : source_color = vec3(0.20, 0.72, 1.0);
uniform vec3 stolen : source_color = vec3(0.66, 0.28, 1.0);

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 along = MODEL_MATRIX[1].xyz;
	vec3 spot = origin + along * VERTEX.y;
	spot.y -= sin(VERTEX.y * 3.14159) * length(along) * 0.05;
	vec3 side = normalize(cross(along, INV_VIEW_MATRIX[3].xyz - spot));
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot + side * VERTEX.x * width, 1.0);
}

void fragment() {
	float height = 1.0 - UV.y;
	float across = abs(UV.x * 2.0 - 1.0);
	float twist = sin(height * 15.0 - TIME * 11.0) * 0.34;
	float strand = exp(-pow((UV.x * 2.0 - 1.0 - twist) * 5.5, 2.0)) + exp(-pow((UV.x * 2.0 - 1.0 + twist) * 7.5, 2.0)) * 0.7;
	float beads = 0.6 + 0.4 * sin(height * 34.0 - TIME * 17.0);
	ALBEDO = mix(tint, stolen, smoothstep(0.55, 1.0, height)) * (strand * beads + exp(-across * across * 9.0) * 0.28);
	ALPHA = strength * smoothstep(0.0, 0.06, height) * (1.0 - smoothstep(0.94, 1.0, height)) * (1.0 - smoothstep(0.8, 1.0, across));
}
