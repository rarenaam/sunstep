shader_type spatial;
render_mode diffuse_lambert;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Pebbles that let go of the ground around the circle, float up and crumble.
// While `orbit` grows they join a ring around the circle.

uniform float orbit = 0.0;
varying vec3 place;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	float clock = rain_beat.x * 0.55 + TIME * 0.45 * step(0.01, orbit);
	float beat = clock * (0.05 + 0.05 * luck.w) + luck.y;
	float age = fract(beat);
	float turn = luck.x * TAU + floor(beat) * 2.4 + TIME * 0.02;
	float away = 5.9 + 3.6 * luck.z;
	vec3 seat = vec3(MIDDLE.x + cos(turn) * away, 5.7 + age * age * 4.6, MIDDLE.y + sin(turn) * away);
	float size = (0.035 + 0.085 * luck.w * luck.w) * smoothstep(0.0, 0.06, age) * smoothstep(1.0, 0.75, age);
	float round_turn = luck.x * TAU + TIME * (0.9 + 0.5 * luck.y);
	float reach = 3.9 + 1.3 * luck.z;
	vec3 ring = vec3(MIDDLE.x + cos(round_turn) * reach, 7.5 + 2.6 * luck.y + 0.25 * sin(TIME * 1.4 + luck.x * 20.0), MIDDLE.y + sin(round_turn) * reach);
	seat = mix(seat, ring, orbit);
	size = mix(size, 0.05 + 0.13 * luck.w, orbit);
	float a = TIME * (0.4 + luck.x) + luck.y * 9.0;
	mat3 spin = mat3(vec3(cos(a), 0.0, -sin(a)), vec3(0.0, 1.0, 0.0), vec3(sin(a), 0.0, cos(a))) * mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(a * 0.7), sin(a * 0.7)), vec3(0.0, -sin(a * 0.7), cos(a * 0.7)));
	VERTEX = spin * VERTEX * size + seat;
	NORMAL = spin * NORMAL;
	place = VERTEX;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	MODELVIEW_NORMAL_MATRIX = mat3(VIEW_MATRIX);
}

void fragment() {
	ALBEDO = vec3(0.24, 0.20, 0.32);
	EMISSION = magic_tint(place.xz, 0.2) * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) * (0.35 + 0.8 * orbit) * awakening.z;
	ROUGHNESS = 0.7;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
