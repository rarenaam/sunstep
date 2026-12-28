shader_type sky;
#include "res://shaders/air.gdshaderinc"
// One sky for every mood: a gradient, a warm band where the sun is, and two
// decks of clouds that catch its light.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform vec3 zenith : source_color = vec3(0.2, 0.2, 0.42);
uniform vec3 middle : source_color = vec3(0.5, 0.4, 0.6);
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.7, 0.6);
uniform vec3 cloud_shade : source_color = vec3(0.42, 0.37, 0.52);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float sky_strength = 1.5;
uniform vec3 null_vein : source_color = vec3(0.70, 0.36, 0.98);

float mass_at(vec2 at, float level) {
	vec3 big = textureLod(sky_forms, at, level).rgb;
	float small = textureLod(sky_forms, at * 2.7 + 0.31, level + 1.2).g;
	return big.r * 0.82 + small * 0.18;
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	float toward = max(dot(EYEDIR, sun_way), 0.0);
	float side = air_side(EYEDIR.xz);
	vec3 rgb = mix(air_horizon(EYEDIR.xz), middle * sky_strength, smoothstep(0.02, 0.24 + 0.16 * side, up));
	rgb = mix(rgb, zenith * sky_strength, smoothstep(0.16, 0.75, up));
	rgb += glow_tint * (pow(toward, 6.0) * 0.16 + pow(toward, 48.0) * 0.32);
	if (!AT_CUBEMAP_PASS) {
		rgb += sun_tint * (smoothstep(0.99930, 0.99975, toward) * 5.0 + pow(toward, 900.0) * 1.4);
	}

	// Thin wisps, high up.
	float level = clamp(log2(1.0 / (up + 0.10)) - 1.0, 0.0, 4.0);
	vec2 far_plane = EYEDIR.xz / (up + 0.22);
	float wisps = textureLod(sky_forms, far_plane * vec2(0.10, 0.17) + vec2(air_time * 0.00035, 0.2), level).b;
	wisps = smoothstep(0.50, 0.95, wisps) * smoothstep(0.05, 0.30, up) * 0.30;
	rgb = mix(rgb, mix(cloud_shade, cloud_lit, 0.35 + 0.55 * side) * sky_strength, wisps);

	// The main deck. It passes overhead and runs together at the horizon.
	vec2 plane = EYEDIR.xz / (up + 0.16) * 0.098;
	vec2 sunward = normalize(sun_way.xz + vec2(0.0001, 0.0)) * 0.018;
	if (storm > 0.0) {
		// The deck turns around a point straight above.
		float away = length(EYEDIR.xz) / (0.35 + up);
		float turn = storm * (away * 0.95 - air_time * 0.030);
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		plane = spin * plane;
		sunward = spin * sunward;
	}
	plane += vec2(air_time * 0.0009, air_time * 0.0004) + 0.17;
	float mass = mass_at(plane, level);
	float ahead = mass_at(plane + sunward, level + 0.5);
	float edge = mix(0.72, 0.28, cloud_cover);
	float dense = smoothstep(edge, edge + 0.19, mass) * smoothstep(0.015, 0.13, up);
	// The rim on the side of the sun burns, the belly stays in the shade.
	float rim = clamp((mass - ahead) * 7.0, 0.0, 1.0);
	float thin = 1.0 - smoothstep(edge + 0.02, edge + 0.20, mass);
	float low = 1.0 - smoothstep(0.05, 0.55, up);
	float light = clamp(rim * (0.35 + 0.65 * side) + thin * (0.25 + 0.55 * side) * (0.4 + 0.6 * low), 0.0, 1.0);
	vec3 cloud = mix(cloud_shade * (0.80 + 0.34 * mass), cloud_lit, light) * sky_strength;
	cloud += glow_tint * pow(toward, 7.0) * (thin * 0.6 + rim * 0.35);
	cloud = mix(air_horizon(EYEDIR.xz), cloud, smoothstep(0.0, 0.17, up));
	rgb = mix(rgb, cloud, dense * 0.93);

	if (storm > 0.0) {
		float seam = 1.0 - smoothstep(0.0, 0.05, abs(mass - ahead * 0.3 - 0.37));
		rgb += null_vein * seam * seam * smoothstep(0.10, 0.42, up) * storm * 0.30;
	}
	COLOR = rgb;
}
