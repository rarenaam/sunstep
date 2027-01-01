shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Mist that hangs between the islands: wide, soft cards that turn towards the
// eye. They fade where they meet land, near the eye and at their edges, so no
// card ever shows its shape.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
// Between these distances from the eye a card appears: never a wall in front of
// a jump. Then how softly it meets land, whether it waits for damp air, and how
// solid it is.
uniform vec2 opens = vec2(16.0, 46.0);
uniform float soft = 11.0;
uniform float damp = 0.0;
uniform float solid = 0.42;
varying vec2 seat;
varying vec3 way;
varying vec2 size;
varying vec3 from_eye;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	way = center - CAMERA_POSITION_WORLD;
	vec3 right = normalize(vec3(-way.z, 0.0, way.x) + vec3(0.0001, 0.0, 0.0));
	size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 at = center + right * VERTEX.x * size.x + vec3(0.0, VERTEX.y * size.y, 0.0);
	seat = fract(center.xz * 0.071 + center.y * 0.13);
	vec4 seen = VIEW_MATRIX * vec4(at, 1.0);
	from_eye = seen.xyz;
	POSITION = PROJECTION_MATRIX * seen;
	// Dry air: ground mist costs nothing.
	if (damp > 0.5 && haze_traits.y <= 0.12) {
		POSITION = vec4(0.0, 0.0, -2.0, 1.0);
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	vec2 drift = vec2(TIME * 0.0016, 0.0);
	vec2 at = UV * size * 0.0062 * vec2(1.0, 1.7) + seat;
	float puff = texture(sky_forms, at + drift).r * 0.72 + texture(sky_forms, at * 2.3 - drift * 1.6).r * 0.28;
	float form = smoothstep(1.0, 0.25, length(p * vec2(1.0, 1.05)));
	float dense = form * smoothstep(0.16, 0.62, puff + form * 0.18);

	float raw = texture(depth_map, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
	float room = -behind.z / behind.w + from_eye.z;
	dense *= raw <= 0.0 ? 1.0 : smoothstep(0.0, soft, room);
	dense *= smoothstep(opens.x, opens.y, length(from_eye));
	dense *= mix(1.0, smoothstep(0.12, 0.50, haze_traits.y), damp);

	float side = air_side(way.xz);
	vec3 open = air_horizon(way.xz);
	ALBEDO = mix(open * 1.10, mix(shade_tint * 0.6 + cloud_tint * 0.55, air_cloud(1.0, side), 0.5), 0.45 + 0.35 * puff);
	ALPHA = dense * solid;
}
