shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Light around the wizard. COLOR.r tells what a face is: 0 a ribbon that winds
// around him, 0.5 a beam into the sky, 1 the glow behind him. UV2 holds the
// corner of the last two, which turn to the eye.

uniform float strength = 1.0;
varying flat float kind;
varying vec3 place;

void vertex() {
	kind = COLOR.r;
	vec3 seat = MODEL_MATRIX[3].xyz;
	if (kind > 0.25) {
		vec3 way = CAMERA_POSITION_WORLD - seat;
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
		VERTEX = seat + right * UV2.x + vec3(0.0, UV2.y, 0.0);
		if (kind > 0.75) {
			VERTEX -= normalize(way) * 0.9;
		}
	}
	place = VERTEX;
}

void fragment() {
	vec3 rgb;
	if (kind < 0.25) {
		float across = abs(UV.y * 2.0 - 1.0);
		float run = fract(UV.x * 1.0 - TIME * 0.16);
		float body = exp(-across * across * 26.0) * 0.9 + exp(-across * across * 4.0) * 0.14;
		float ends = smoothstep(0.0, 0.18, UV.x) * smoothstep(1.0, 0.80, UV.x);
		rgb = magic_tint(place.xz, 0.4) * body * ends * (0.25 + 1.1 * pow(run, 3.0) + 0.5 * awakening.w);
	} else if (kind < 0.75) {
		float across = abs(UV.x * 2.0 - 1.0);
		float wisps = soft_grain(vec2(UV.x * 7.0, UV.y * 9.0 - TIME * 0.5)) * 0.6 + 0.4;
		rgb = magic_tint(place.xz, 0.2) * (exp(-across * across * 9.0) * 0.20 + exp(-across * across * 130.0) * 0.24) * wisps * pow(1.0 - UV.y, 1.5) * smoothstep(0.0, 0.06, UV.y);
	} else {
		float away = length(UV * 2.0 - 1.0);
		float ring = exp(-pow((away - 0.60) * 26.0, 2.0)) * 0.16;
		rgb = magic_tint(place.xz, 0.1) * (pow(max(0.0, 1.0 - away), 1.8) * 0.62 + ring);
	}
	ALBEDO = rgb * strength * awakening.z * (0.80 + 0.45 * awakening.w);
}
