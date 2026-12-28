shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
// Banks of cloud: round shapes whose edges dissolve into wisps.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform float sink_level = -45.0;
varying vec3 facing;
varying vec3 place;
varying vec2 seat;

void vertex() {
	facing = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(1.0, 0.45, 1.0)));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seat = MODEL_MATRIX[3].xz * 0.013;
}

void fragment() {
	vec3 outward = normalize(facing);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec2 at = vec2(place.x + place.z, place.y * 1.5) * 0.0105 + seat;
	float billow = texture(sky_forms, at + vec2(TIME * 0.0010, 0.0)).g * 0.6 + texture(sky_forms, at * 2.6 - vec2(TIME * 0.0014, 0.0)).g * 0.4;
	float light = dot(outward, sun_way) * 0.5 + 0.5 + (billow - 0.5) * 0.55 + outward.y * 0.12;
	vec2 way = place.xz - CAMERA_POSITION_WORLD.xz;
	float side = air_side(way);
	vec3 rgb = mix(cloud_dark * 1.25, cloud_dark * 1.6 + shade_tint * 0.25, smoothstep(0.15, 0.55, light));
	rgb = mix(rgb, cloud_tint * (0.70 + 0.35 * side), smoothstep(0.50, 0.98, light));
	float rim = 1.0 - clamp(dot(outward, eye), 0.0, 1.0);
	rgb += glow_tint * pow(side, 5.0) * rim * rim * 0.35;
	// Melt into the cloud sea at the foot and into the haze far away.
	float away = length(way);
	ALBEDO = mix(rgb, air_horizon(way), smoothstep(40.0, 420.0, away) * 0.90);
	float solid = smoothstep(0.98, 0.42, rim + (0.5 - billow) * 0.55);
	ALPHA = solid * smoothstep(-2.0, 6.0, place.y - sink_level) * smoothstep(8.0, 30.0, length(place - CAMERA_POSITION_WORLD));
}
