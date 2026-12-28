shader_type spatial;
#include "res://shaders/essence_land.gdshaderinc"
// Pieces of an island that is coming apart. They hang in the air and drift
// further out as the well loses its strength.

uniform float drift = 0.0;
varying vec3 place;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 out_way = normalize(origin.xz - well);
	float beat = TIME * 0.55 + origin.x * 0.7 + origin.z * 0.4;
	vec3 shift = vec3(out_way.x, 0.0, out_way.y) * drift * 4.2 + vec3(0.0, sin(beat) * 0.35 + drift * 1.1 - 0.6, 0.0);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + shift;
	place = world;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	float lost = essence_lost(place.xz, 0.0);
	ALBEDO = mix(COLOR.rgb, essence_ash(COLOR.rgb), lost);
	float seam = abs(sin(place.x * 2.3 + sin(place.y * 3.1)) * cos(place.z * 2.1 - place.y));
	EMISSION = NULL_LIGHT * (1.0 - smoothstep(0.0, 0.055, seam)) * lost * 0.7;
	ROUGHNESS = 0.95;
}
