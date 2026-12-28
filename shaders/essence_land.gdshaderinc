// Land that lives off a well of Essence. Within the living radius it keeps its
// colors. Beyond that it is ashen, with the light of the Null in its cracks.

uniform vec2 well = vec2(0.0);
uniform float living = 10000.0;

const vec3 NULL_LIGHT = vec3(0.42, 0.10, 0.95);
const vec3 ESSENCE_LIGHT = vec3(0.10, 0.62, 1.0);

// 0 where the land lives, 1 where it has been drained.
float essence_lost(vec2 at, float rough) {
	return smoothstep(-1.0, 1.0, distance(at, well) - living + rough);
}

// Bright along the line where life gives way.
float essence_front(vec2 at, float rough) {
	float gap = distance(at, well) - living + rough;
	return exp(-gap * gap * 2.4);
}

vec3 essence_ash(vec3 color) {
	float shade = dot(color, vec3(0.34, 0.50, 0.16));
	return (mix(vec3(shade), color, 0.08) * 0.58 + 0.010) * vec3(1.0, 0.93, 1.08);
}
