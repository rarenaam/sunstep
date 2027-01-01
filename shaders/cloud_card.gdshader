shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/clouds.gdshaderinc"
// Single clouds around the islands. Each card shows one of the four clouds of
// tools/build_clouds.py, lit by the sun of the moment. INSTANCE_CUSTOM: which
// cloud, mirrored or not, and how solid.

uniform sampler2D cloud_heaps : filter_linear_mipmap, repeat_disable;
varying vec3 way;
varying vec3 right;
varying flat vec4 traits;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	way = center - CAMERA_POSITION_WORLD;
	right = normalize(vec3(-way.z, 0.0, way.x) + vec3(0.0001, 0.0, 0.0));
	vec3 at = center + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	traits = INSTANCE_CUSTOM;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float mirror = traits.y > 0.5 ? -1.0 : 1.0;
	vec2 uv = vec2((UV.x - 0.5) * mirror + 0.5, UV.y);
	float pick = floor(traits.x * 3.99);
	vec2 seat = vec2(mod(pick, 2.0), floor(pick * 0.5));
	vec4 form = texture(cloud_heaps, (seat + clamp(uv, vec2(0.004), vec2(0.996))) * 0.5);
	vec2 lean = form.rg * 2.0 - 1.0;
	lean.x *= mirror;
	vec3 ahead = normalize(way);
	vec3 sun = vec3(dot(sun_way, right), sun_way.y, -dot(sun_way, normalize(vec3(way.x, 0.0, way.z))));
	vec3 outward = vec3(lean.x * 1.2, -lean.y * 1.2, sqrt(max(1.0 - dot(lean, lean), 0.05)));
	float side = air_side(way.xz);
	vec3 rgb = cloud_light(dot(normalize(outward), sun) * 0.75 + 0.18, mix(0.45, 1.0, form.b), 1.0, side);
	// Alone in the open air a cloud takes on more of the sky around it.
	rgb = mix(rgb, mix(haze_tint, cloud_tint, 0.45), 0.30);
	// Before the sun a bright rim runs around them.
	float toward = max(dot(ahead, sun_way), 0.0);
	rgb += glow_tint * pow(toward, 5.0) * (1.0 - form.a * form.b) * 0.55;
	float away = length(way);
	ALBEDO = mix(rgb, air_sky(ahead), (1.0 - exp(-max(away - 60.0, 0.0) * 0.0036)) * 0.90);
	ALPHA = form.a * traits.z * smoothstep(40.0, 90.0, away);
}
