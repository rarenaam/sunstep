shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Thin white threads of wind. A thread runs along its path once and is gone.
// UV.x is the place along it, UV.y the side, COLOR.r how late it starts.
// NORMAL holds the direction of the path.

uniform float age = 1.0;
uniform float strength = 0.5;
uniform float width = 0.03;
varying float late;

void vertex() {
	late = COLOR.r;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 along = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 across = normalize(cross(along, CAMERA_POSITION_WORLD - at) + vec3(0.0, 1e-4, 0.0));
	at += across * (UV.y - 0.5) * width * sin(UV.x * PI) * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float now = clamp((age - late * 0.35) / 0.65, 0.0, 1.0);
	float head = now * 1.5;
	float seen = smoothstep(head, head - 0.12, UV.x) * smoothstep(head - 0.95, head - 0.35, UV.x);
	float soft = smoothstep(0.0, 0.5, UV.y) * smoothstep(1.0, 0.5, UV.y);
	vec3 light = shade_tint * 1.1 + sun_tint * 0.75;
	// White by day, and never brighter than the night around it.
	ALBEDO = mix(light, vec3(max(light.r, max(light.g, light.b))), 0.75);
	ALPHA = strength * seen * soft * (1.0 - now * now) * smoothstep(0.0, 0.04, now);
}
