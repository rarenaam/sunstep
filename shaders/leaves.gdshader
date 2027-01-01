shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Crowns, bushes and ivy: round shapes with a texture of leaves, and sprigs that
// break up their outline. COLOR.rgb is the tint in sRGB, COLOR.a how far it
// sways. UV2.x is the size of a sprig, 0 for a round shape and -1 for a petal or
// a blade.

uniform sampler2D leaf_sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray craft_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap, repeat_enable;
uniform float amplitude = 0.18;
uniform float wind_rate = 1.5;
// What light turns into on its way through a leaf.
uniform vec3 through = vec3(1.15, 1.0, 0.45);
// Sprigs shrink away between these distances (see PictureQuality).
global uniform vec2 sprig_range;

const float CANOPY = 9.0;
varying vec3 tint;
varying vec3 place;
varying flat float sprig;
// 1 on the underside of a crown.
varying float below;

void vertex() {
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	sprig = UV2.x;
	below = smoothstep(0.25, -0.55, normalize(NORMAL).y);
	vec3 seat = VERTEX - MODEL_MATRIX[3].xyz;
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.27));
	float sway = sin(TIME * wind_rate + phase + seat.y * 0.57) + 0.4 * sin(TIME * wind_rate * 2.7 + phase * 1.7 + seat.x);
	float flutter = sin(TIME * 2.3 + phase * 1.29 + seat.z * 0.8);
	VERTEX.x += sway * COLOR.a * amplitude * 0.7;
	VERTEX.z += flutter * COLOR.a * amplitude * 0.45;
	if (sprig > 0.0) {
		// Each sprig turns its face to the eye.
		vec3 way = CAMERA_POSITION_WORLD - VERTEX;
		float away = length(way);
		way /= max(away, 0.001);
		float size = sprig * length(MODEL_MATRIX[0].xyz);
		size *= 1.0 - smoothstep(sprig_range.x, sprig_range.y, away);
		size *= smoothstep(0.9, 2.6, away);
		size *= smoothstep(-0.55, -0.15, dot(normalize(NORMAL), way));
		float turn = fract(sin(dot(seat.xz + seat.y, vec2(12.9898, 78.233))) * 437.585) * TAU + 0.16 * sway;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
		vec3 up = cross(way, right);
		vec2 corner = (fract(UV * 2.0 + 0.0001) - 0.5);
		corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * corner;
		VERTEX += (right * corner.x + up * corner.y) * size + way * size * 0.10;
	}
	place = VERTEX;
}

void fragment() {
	// Leaves right in front of the lens would fill the whole picture. Sprigs
	// shrink (see above), and the round shapes open up between their leaves.
	float close = smoothstep(0.8, 3.4, length(VERTEX));
	vec3 color;
	float hollow = 1.0;
	if (sprig > 0.0) {
		vec4 leaf = texture(leaf_sheet, UV);
		if (leaf.a < 0.42) {
			discard;
		}
		// The paint of a leaf is loud up close. Keep its shape, tame its contrast.
		color = tint * mix(vec3(dot(leaf.rgb, vec3(0.34))), leaf.rgb, 0.62) * 1.75 + tint * 0.20;
	} else if (sprig < 0.0) {
		color = tint;
	} else {
		vec2 uv = UV * 0.55;
		Layer face = read_layer(craft_color, craft_relief, uv, CANOPY, dFdx(uv), dFdy(uv));
		if (face.height * 0.86 + 0.07 < 1.0 - close) {
			discard;
		}
		color = tint * face.color * 2.0;
		hollow = smoothstep(0.08, 0.60, face.height);
		NORMAL = bump(FRONT_FACING ? NORMAL : -NORMAL, VERTEX, uv, face.slope * 0.9);
	}
	if (living < 9000.0) {
		color = mix(color, essence_ash(color), essence_lost(place.xz, 0.0)) + ESSENCE_LIGHT * essence_front(place.xz, 0.0) * 0.12;
	}
	// Old and young leaves, and dust from the summer: no pure green.
	color = mix(vec3(dot(color, vec3(0.30, 0.55, 0.15))), color, 0.80) * vec3(1.10, 0.96, 0.92);
	ALBEDO = color;
	// Leaves light each other, so the shade below them stays green.
	EMISSION += color * vec3(0.86, 0.92, 0.70) * dot(shade_tint, vec3(0.62)) * (0.55 + 0.45 * hollow);
	// A crown glows on its underside: light falls through the leaves above and
	// comes back up from the grass.
	EMISSION += color * (through * sun_tint * 0.32 + shade_tint * 1.45) * below * mix(0.35, 1.0, hollow);
	// Low sun shines through the leaves.
	BACKLIGHT = color * through * 0.9;
	ROUGHNESS = 0.78;
	SPECULAR = 0.12;
	AO = mix(0.60, 1.0, hollow);
	AO_LIGHT_AFFECT = 0.3;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}

void light() {
	// Lanterns hang between the leaves. The closest leaves do not burn out.
	float power = LIGHT_IS_DIRECTIONAL ? ATTENUATION : min(ATTENUATION, 0.75);
	float front = max(0.0, (dot(NORMAL, LIGHT) + 0.75) / 3.06);
	DIFFUSE_LIGHT += LIGHT_COLOR * power / PI * (front + (1.0 - front) * BACKLIGHT);
}
