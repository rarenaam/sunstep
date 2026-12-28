shader_type spatial;
#include "res://shaders/essence_land.gdshaderinc"
// Stonework on land that lives off a well. Vertex colors are sRGB.

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	float lost = essence_lost(place.xz, sin(place.y * 1.3) * 0.5);
	ALBEDO = mix(tint, essence_ash(tint), lost * 0.92);
	EMISSION = ESSENCE_LIGHT * essence_front(place.xz, sin(place.y * 1.3) * 0.5) * 0.22;
	ROUGHNESS = 0.91;
}
