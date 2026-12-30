shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The trail of somebody who comes down as light. It always faces the camera.

uniform vec3 tone : source_color = vec3(0.48, 0.78, 1.0);
// Light that stands still has no bright foot.
uniform float soft : hint_range(0.0, 1.0) = 0.0;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 way = normalize((CAMERA_POSITION_WORLD - center) * vec3(1.0, 0.0, 1.0));
	vec3 right = cross(vec3(0.0, 1.0, 0.0), way);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(center + right * VERTEX.x + vec3(0.0, VERTEX.y * MODEL_MATRIX[1].y, 0.0), 1.0);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = mix(pow(UV.y, 2.2), smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.5, UV.y), soft);
	ALBEDO = tone * pow(across, 1.6) * along * 1.5;
}
