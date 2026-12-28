shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Amethyst: dark at the foot, bright inside, with planes that seem to lie
// below the surface. UV.y runs from foot to tip.

uniform float strength = 1.0;
varying vec3 place;
varying vec3 seat;
varying float near;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	seat = VERTEX * 2.6;
	near = smoothstep(5.0, 1.2, length(place.xz - walker.xz));
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 out_way = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float facing = clamp(dot(out_way, eye), 0.0, 1.0);
	// Looks a little further in for every plane.
	float inside = 0.0;
	for (int i = 1; i <= 2; i++) {
		vec3 p = seat - eye * float(i) * 0.55 * (0.4 + facing);
		inside += pow(1.0 - abs(soft_grain(p.xy * 1.6 + p.z * 1.1 + float(i) * 5.0) - 0.5) * 2.0, 5.0) / float(i);
	}
	float edge = pow(1.0 - facing, 2.5);
	float breath = 0.80 + 0.20 * sin(TIME * 0.9 + dot(floor(place.xz * 0.5), vec2(1.7, 2.9)));
	vec3 magic = magic_tint(place.xz, 0.05);
	vec3 hot = magic_tint(place.xz, 0.6);
	ALBEDO = vec3(0.14, 0.05, 0.26) * (0.5 + 0.8 * UV.y);
	EMISSION = (magic * (0.16 + 0.30 * UV.y) + hot * inside * (0.22 + 0.35 * UV.y) + hot * edge * 0.35) * breath * strength * (0.8 + 0.9 * near) * awakening.z
		+ PALE_BLUE * wave_at(place.xz) * 0.8;
	ROUGHNESS = 0.12;
	SPECULAR = 0.7;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
