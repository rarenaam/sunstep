shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque, shadows_disabled;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Falling water: strands of light and dark that stretch as they speed up, and
// a ragged edge. UV is meters across and seconds since the lip.

uniform sampler2D water_relief : filter_linear_mipmap, repeat_enable;
uniform vec3 deep_tint : source_color = vec3(0.24, 0.50, 0.74);
uniform vec3 foam_tint : source_color = vec3(0.92, 0.97, 1.0);
varying vec3 place;
varying float vanish;
varying float dry;

void vertex() {
	vanish = COLOR.a;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dry = living < 9000.0 ? essence_lost(place.xz, 0.0) : 0.0;
}

void fragment() {
	float fall = UV.y - TIME;
	float wide = texture(water_relief, vec2(UV.x * 0.17, fall * 0.20)).b;
	float fine = texture(water_relief, vec2(UV.x * 0.62 + 0.3, fall * 0.33)).b;
	float mist = texture(water_relief, vec2(UV.x * 0.23 + 0.7, fall * 0.52)).a;
	float strands = wide * 0.48 + fine * 0.52;
	float lip = 1.0 - smoothstep(0.05, 0.25, UV.y);
	float white = smoothstep(0.42, 0.68, strands + UV2.y * 0.10 + lip * 0.22) * 0.75 + smoothstep(0.5, 0.8, mist) * 0.35;
	vec3 tint = mix(deep_tint * (0.55 + 0.75 * strands), foam_tint, clamp(white, 0.0, 1.0));
	// It keeps the last light of the sky longer than the rock behind it.
	vec3 light = shade_tint * 1.35 + sun_tint * 0.45 + vec3(0.20, 0.26, 0.34);
	float side = 1.0 - abs(UV2.x * 2.0 - 1.0);
	float ragged = smoothstep(0.02, 0.22, side - (1.0 - strands) * 0.26 * smoothstep(0.0, 0.4, UV.y));
	float ending = 1.0 - smoothstep(0.42, 0.98, UV2.y + (strands - 0.5) * 0.45);
	ALBEDO = tint * light;
	ALPHA = mix(0.74, 0.97, white) * ragged * mix(1.0, ending, vanish) * (1.0 - dry);
	ALPHA *= 1.0 - 0.85 * water_eye.x * step(water_eye.y - 0.6, place.y);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
