shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// A long torn banner with a sign on it. UV runs over the cloth, from the pole
// down. UV2.x is the sign.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D runes : filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 place;
varying vec3 tint;

void vertex() {
	float down = UV.y;
	float seat = MODEL_MATRIX[3].x + MODEL_MATRIX[3].z;
	float beat = TIME * mix(0.25, 1.0, rain_beat.y);
	float wave = sin(beat * 1.7 - down * 4.2 + seat) * 0.13 + sin(beat * 3.1 - down * 8.0 + UV.x * 3.0) * 0.035;
	VERTEX.z += wave * down;
	VERTEX.x += sin(beat * 1.1 + seat) * 0.05 * down * down;
	NORMAL = normalize(vec3(-cos(UV.x * PI * 3.0 + down * 1.6) * 0.38, 0.0, 1.0));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = COLOR.rgb;
}

void fragment() {
	float ragged = soft_grain(vec2(UV.x * 9.0 + 3.0, 1.0)) * 0.12 + soft_grain(vec2(UV.x * 31.0, 5.0)) * 0.05;
	// It ends in three points.
	float points = 0.80 + 0.17 * abs(fract(UV.x * 1.5 + 0.25) * 2.0 - 1.0) - ragged;
	float hole = soft_grain(UV * vec2(7.0, 15.0) + 9.0) * 0.7 + soft_grain(UV * vec2(19.0, 40.0)) * 0.3;
	if (UV.y > points || (hole > 0.80 && UV.y > 0.45)) {
		discard;
	}
	vec3 weave = texture(craft_color, vec3(UV * vec2(2.2, 6.6), 4.0)).rgb;
	float fold = 0.5 + 0.5 * sin(UV.x * PI * 3.0 + UV.y * 1.6);
	vec2 sign_uv = (UV - vec2(0.5, 0.40)) * vec2(1.25, 3.6 * 1.25) + 0.5;
	float shape = sign_uv.x > 0.0 && sign_uv.x < 1.0 && sign_uv.y > 0.0 && sign_uv.y < 1.0 ? sign_soft(runes, UV2.x, sign_uv, 1.0) : 0.0;
	float carved = smoothstep(0.42, 0.6, shape);
	float seam = smoothstep(0.075, 0.06, min(UV.x, 1.0 - UV.x)) * smoothstep(0.02, 0.035, min(UV.x, 1.0 - UV.x));
	vec3 thread = vec3(0.42, 0.36, 0.55);
	vec3 color = mix(vec3(0.085, 0.030, 0.130), vec3(0.030, 0.015, 0.060), UV.y) * weave * 2.4 * (0.55 + 0.7 * fold);
	color = mix(color, thread * (0.6 + 0.6 * weave.g), max(carved, seam * 0.8));
	ALBEDO = color;
	EMISSION = magic_tint(place.xz, 0.2) * (carved * 0.65 + smoothstep(0.03, 0.4, shape) * 0.08) * awakening.z * (0.55 + 0.45 * sin(TIME * 0.8 + place.x))
		+ BLUE * wave_at(place.xz) * (0.3 + carved) + color * dot(shade_tint, vec3(0.35));
	BACKLIGHT = color * 0.8;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
