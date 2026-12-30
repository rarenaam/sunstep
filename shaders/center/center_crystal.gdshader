shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// The crystal that once held every world together. Clear, with old light deep
// inside, and seams that burn where it is coming apart. UV.y runs from foot to
// tip, vertex alpha is 1 along a break.

uniform float unrest = 0.3;
uniform vec3 deep : source_color = vec3(0.20, 0.32, 0.62);
uniform vec3 clear : source_color = vec3(0.72, 0.88, 1.0);
uniform vec3 ember : source_color = vec3(1.0, 0.66, 0.30);
varying vec3 seat;
varying vec3 place;
varying float broken;

void vertex() {
	seat = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	broken = COLOR.a;
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(out_way, eye), 0.0, 1.0);
	float inside = 0.0;
	for (int i = 1; i <= 3; i++) {
		vec3 p = seat * 0.55 - eye * float(i) * 0.7 * (0.4 + facing);
		inside += pow(1.0 - abs(soft_grain(p.xy * vec2(1.5, 0.55) + p.z * 1.1 + float(i) * 5.0) - 0.5) * 2.0, 5.0) / float(i);
	}
	// Splits that run up through it, thin and never closed.
	vec2 along = vec2(atan(seat.z, seat.x) * 1.6 + soft_grain(vec2(seat.y * 0.9, 1.0)) * 1.2, seat.y * 0.16);
	float seam = abs(soft_grain(along * vec2(1.6, 1.0) + 2.0) - 0.5);
	float vein = (1.0 - smoothstep(0.004, 0.030, seam)) * smoothstep(0.35, 0.65, soft_grain(vec2(seat.y * 0.7, seat.x + 5.0)));
	float breath = 0.78 + 0.22 * sin(TIME * (0.8 + unrest) + seat.y * 0.5);
	float edge = pow(1.0 - facing, 2.6);
	vec3 heart = mix(clear, ember, smoothstep(0.62, 0.25, UV.y) * 0.45);
	ALBEDO = mix(deep, clear, 0.25 + 0.3 * UV.y) * (0.22 + 0.25 * inside);
	EMISSION = (mix(deep, clear, 0.25) * 0.40 + heart * inside * 0.42 + clear * edge * 0.55) * breath * (1.0 - broken)
		+ ember * (vein * (0.40 + 0.8 * unrest) * (1.0 - broken) + broken * (0.26 + 0.55 * inside + 0.25 * unrest)) * (0.7 + 0.5 * breath);
	ROUGHNESS = 0.10;
	SPECULAR = 0.75;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
