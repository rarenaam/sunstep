shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Clouds that drift between the far islands: soft painted shapes on cards.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
varying vec2 seat;
varying vec3 way;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	way = center - CAMERA_POSITION_WORLD;
	vec3 right = normalize(vec3(-way.z, 0.0, way.x));
	vec3 at = center + right * VERTEX.x * length(MODEL_MATRIX[0].xyz) + vec3(0.0, VERTEX.y * length(MODEL_MATRIX[1].xyz), 0.0);
	seat = fract(MODEL_MATRIX[1].xy * 1.7 + length(MODEL_MATRIX[0].xyz) * 0.37);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

float mass_at(vec2 uv) {
	vec2 at = uv * vec2(0.30, 0.13) + seat;
	return textureLod(sky_forms, at, 3.4).r * 0.86 + textureLod(sky_forms, at * 2.2 + vec2(TIME * 0.0012, 0.0), 3.4).r * 0.14;
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	// Flat below, billowing above.
	float form = 1.0 - length(vec2(p.x, p.y < 0.25 ? (p.y - 0.25) * 0.82 : (p.y - 0.25) * 1.9));
	float mass = mass_at(UV);
	float dense = smoothstep(0.42, 1.05, mass * 0.80 + form * 0.62);
	vec2 up = vec2(sign(dot(cross(normalize(way), vec3(0.0, 1.0, 0.0)), sun_way)) * 0.06, -0.09);
	float light = clamp(0.40 + (mass - mass_at(UV + up)) * 2.2 - p.y * 0.35, 0.0, 1.0);
	float side = air_side(way.xz);
	vec3 rgb = air_cloud(light * (0.90 - 0.30 * side), side);
	// Before the sun a bright rim runs around them.
	rgb += glow_tint * pow(side, 4.0) * (1.0 - dense) * 0.20;
	float away = length(way);
	ALBEDO = mix(rgb, air_sky(way / max(away, 0.001)), smoothstep(60.0, 460.0, away) * 0.82);
	ALPHA = dense * 0.58 * smoothstep(1.0, 0.7, abs(p.x)) * smoothstep(1.0, 0.7, abs(p.y));
}
