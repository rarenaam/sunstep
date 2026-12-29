shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Signs of light: cut into standing stones, or as a floating band of them. UV
// counts signs along the band. The first one comes from COLOR.r, COLOR.g is
// how bright it burns and COLOR.b how much of a ribbon lies behind it.

uniform sampler2D runes : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float pace = 0.12;
uniform float strength = 1.0;
varying vec3 place;
varying float seat;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seat = COLOR.r * 255.0;
}

void fragment() {
	float cell = floor(UV.x);
	float shape = sign_soft(runes, 4.0 * step(0.5, COLOR.b) + seat + cell * 5.0, vec2(fract(UV.x), UV.y), 1.0);
	float carved = smoothstep(0.42, 0.60, shape);
	float halo = smoothstep(0.02, 0.45, shape) * 0.30;
	float rim = smoothstep(0.10, 0.02, min(UV.y, 1.0 - UV.y)) * COLOR.b;
	float lit = 0.45 + 0.75 * pow(0.5 + 0.5 * sin(TIME * pace * TAU + (cell + seat) * 1.7), 2.0);
	vec3 magic = magic_tint(place.xz, 0.12);
	vec3 rgb = mix(magic, magic_tint(place.xz, 0.45), carved * 0.6) * (carved * 0.92 + halo + rim * 0.6 + COLOR.b * 0.05) * lit;
	rgb *= COLOR.g * strength * awakening.z * (0.75 + 0.55 * awakening.w);
	rgb += PALE_BLUE * (carved + rim) * wave_at(place.xz) * 1.5;
	ALBEDO = rgb;
	FOG = vec4(0.0, 0.0, 0.0, air_haze(place, CAMERA_POSITION_WORLD).a);
}
