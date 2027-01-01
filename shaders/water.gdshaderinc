// Water of the brook, the tarn and the springs. With CLEAR_WATER it looks at
// what is behind it: the bed bends and sinks away into the color of the water,
// foam gathers around everything that stands in it, and the banks mirror.
// UV is how deep the water is and how far from the bank, UV2 how it flows.
// COLOR.r fades the rim, COLOR.g is churned water, COLOR.a is 0 on a trickle
// that is only as deep as UV says.

#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"

uniform sampler2D water_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep_tint : source_color = vec3(0.055, 0.27, 0.33);
uniform vec3 shore_tint : source_color = vec3(0.22, 0.47, 0.44);
// What the water swallows per meter: red first.
uniform vec3 swallow = vec3(0.85, 0.30, 0.25);
// Waves of somebody in the water: x, z, age in seconds and strength.
const int RINGS = 12;
uniform vec4 rings[RINGS];
uniform int ring_count = 0;
uniform int mirror_steps = 0;
#ifdef CLEAR_WATER
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D behind : hint_depth_texture, repeat_disable, filter_nearest;
#endif

varying vec3 place;
varying float dry;

// Low, slow waves that come from three sides. Returns slope and height.
vec3 swell(vec2 at) {
	vec3 sum = vec3(0.0);
	vec2 ways[3] = vec2[3](vec2(0.32, 0.95), vec2(-0.78, 0.62), vec2(0.92, 0.38));
	float lengths[3] = float[3](1.9, 3.1, 5.3);
	for (int i = 0; i < 3; i++) {
		float turn = dot(at, ways[i]) * lengths[i] - TIME * (0.9 + 0.35 * float(i));
		sum.xy += ways[i] * cos(turn) * lengths[i] / float(i + 1);
		sum.z += sin(turn) / float(i + 1);
	}
	return sum;
}

vec3 ring_waves(vec2 at) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < ring_count; i++) {
		vec2 away = at - rings[i].xy;
		float gap = length(away);
		float age = rings[i].z;
		float front = gap - 0.12 - age * 1.25;
		float power = rings[i].w * exp(-age * 1.25) * exp(-front * front * mix(16.0, 3.0, clamp(age * 0.5, 0.0, 1.0)));
		sum.xy += away / max(gap, 0.05) * cos(front * 13.0) * power;
		// White for a moment, where it was hit.
		sum.z += rings[i].w * exp(-gap * gap * 2.6 / (0.25 + age * 1.1)) * exp(-age * 2.1);
	}
	return sum;
}

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dry = living < 9000.0 ? essence_lost(place.xz, 0.0) : 0.0;
	// Waves calm down towards the bank, so the shore line stays closed.
	float room = COLOR.a * smoothstep(0.05, 0.9, UV.x) * (1.0 - dry);
	VERTEX.y += swell(place.xz).z * 0.016 * room;
	place.y += swell(place.xz).z * 0.016 * room;
}

// The relief, carried along by the stream. Two copies take turns, so it never
// gets stretched.
vec4 carried(vec2 at, vec2 flow, float size, float pace) {
	float beat = TIME * pace + soft_grain(at * 0.25) * 0.6;
	float a = fract(beat);
	float b = fract(beat + 0.5);
	vec4 first = texture(water_relief, (at - flow * (a - 0.5) / pace) / size);
	vec4 second = texture(water_relief, (at - flow * (b - 0.5) / pace) / size + 0.47);
	return mix(first, second, abs(a * 2.0 - 1.0));
}

// The light in the water itself.
vec3 water_light(float lit) {
	return shade_tint * 1.15 + sun_tint * lit;
}

#ifdef CLEAR_WATER
vec3 seen_at(vec2 uv, mat4 from_screen) {
	float depth = textureLod(behind, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 at = from_screen * vec4(vec3(uv, depth) * 2.0 - 1.0, 1.0);
#else
	vec4 at = from_screen * vec4(uv * 2.0 - 1.0, depth, 1.0);
#endif
	return at.xyz / at.w;
}
#endif
