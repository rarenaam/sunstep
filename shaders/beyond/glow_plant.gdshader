shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Plants that make their own light. COLOR.rgb is the tint, COLOR.a how much it
// shines, UV.x runs from root to tip and UV.y across a leaf. They light up and
// lean away when somebody comes close.

varying vec3 tint;
varying vec3 place;
varying float near;

void vertex() {
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	vec3 root = MODEL_MATRIX[3].xyz;
	float phase = dot(root.xz, vec2(0.71, 0.43));
	float up = UV.x * UV.x;
	float slow = rain_beat.y;
	vec2 sway = vec2(sin(TIME * 1.2 * slow + phase + VERTEX.y), cos(TIME * 0.9 * slow + phase * 1.7)) * 0.045;
	vec2 from = root.xz - walker.xz;
	float away = length(from);
	near = smoothstep(4.2, 0.8, away) * smoothstep(3.0, 1.5, abs(walker.y - root.y));
	sway += from / max(away, 0.3) * near * 0.16;
	VERTEX.xz += sway * up;
	place = VERTEX;
}

void fragment() {
	float vein = 1.0 - smoothstep(0.03, 0.10, abs(UV.y - 0.5));
	float rim = smoothstep(0.34, 0.50, abs(UV.y - 0.5));
	vec3 color = tint * (0.55 + 0.6 * UV.x);
	vec3 way = normalize(CAMERA_POSITION_WORLD - place);
	float breath = 0.75 + 0.25 * sin(TIME * 1.4 + dot(MODEL_MATRIX[3].xz, vec2(0.9, 1.3)));
	float blue = awake_at(place.xz) * 0.55;
	vec3 light = mix(tint * 2.2, magic_tint(place.xz, 0.4) * dot(tint, vec3(1.2)), 0.25 + blue);
	EMISSION = light * COLOR.a * (0.30 + 0.55 * UV.x + 0.55 * vein + 0.40 * rim) * breath * (0.55 + 1.3 * near) * awakening.z
		+ color * dot(shade_tint, vec3(0.4)) + BLUE * wave_at(place.xz) * COLOR.a;
	ALBEDO = color;
	BACKLIGHT = tint * 0.7;
	ROUGHNESS = 0.42;
	SPECULAR = 0.4;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
