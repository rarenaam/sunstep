shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Spray and mist: soft cards that turn towards the eye. COLOR.a is how dense.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
varying vec2 seat;
varying float dense;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - center;
	float away = length(way);
	way /= max(away, 0.001);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
	vec3 at = center + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + cross(way, right) * VERTEX.y * length(MODEL_MATRIX[1].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	seat = center.xz * 0.37 + center.y * 0.21;
	// Never a wall right in front of the lens.
	dense = COLOR.a * smoothstep(1.5, 6.0, away);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float puff = texture(sky_forms, UV * 0.22 + seat + vec2(TIME * 0.006, TIME * 0.003)).g;
	float solid = smoothstep(1.0, 0.15, length(p) + (0.5 - puff) * 0.9);
	ALBEDO = shade_tint * 0.95 + sun_tint * 0.30 + haze_tint * 0.25;
	ALPHA = solid * dense;
}
