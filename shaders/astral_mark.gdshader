shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The mark on a neck. Its four corners sit on one spot of the skin and are
// spread out here, so that it can grow without a new mesh.

#include "res://shaders/astral_mark.gdshaderinc"

uniform float size = 0.04;
// Pulls the light in front of the hood and the hair around it.
uniform float lift = 0.11;

const float SPAN = 6.0;

varying float turned;

void vertex() {
	vec3 center = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 outward = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	vec3 right = normalize(cross(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0), outward));
	vec3 up = cross(outward, right);
	vec3 away = normalize(center);
	vec2 corner = UV * 2.0 - 1.0;
	vec3 place = center + (right * corner.x - up * corner.y) * size * SPAN;
	turned = smoothstep(0.12, 0.55, -dot(outward, away));
	vec4 seen = PROJECTION_MATRIX * vec4(place, 1.0);
	vec4 nearer = PROJECTION_MATRIX * vec4(place - away * lift, 1.0);
	seen.z = nearer.z / nearer.w * seen.w;
	POSITION = seen;
}

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * SPAN;
	vec4 light = astral_mark(q, max(fwidth(q.x), fwidth(q.y))) * turned;
	ALBEDO = light.rgb;
	ALPHA = light.a;
}
