shader_type sky;
#include "res://shaders/air.gdshaderinc"
// One sky for every mood: a gradient, a warm band where the sun is, a deck of
// clouds overhead and ranges of cloud behind each other along the horizon. The
// shapes come from tools/build_clouds.py.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_deck : filter_linear_mipmap, repeat_enable;
uniform sampler2D cloud_range : filter_linear_mipmap, repeat_enable;
uniform vec3 cloud_lit : source_color = vec3(1.0, 0.7, 0.6);
uniform vec3 cloud_shade : source_color = vec3(0.42, 0.37, 0.52);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float storm : hint_range(0.0, 1.0) = 0.0;
uniform float sky_strength = 1.5;
uniform float stars : hint_range(0.0, 1.0) = 0.0;
// 1 while the moon stands where the sun does by day.
uniform float moon : hint_range(0.0, 1.0) = 0.0;
// Some skies have a light of their own instead.
uniform float disc_share = 1.0;
// How solid the ranges along the horizon are.
uniform float ranges : hint_range(0.0, 1.0) = 1.0;
uniform vec3 null_vein : source_color = vec3(0.70, 0.36, 0.98);

// One range of cloud along the horizon. `times` is how often the picture goes
// around, `foot` where it stands and `veil` how far it has sunk into the haze.
vec3 range_before(vec3 rgb, vec3 eye, float times, float foot, float drift, float veil, float solid) {
	float around = atan(eye.z, eye.x) / TAU;
	float tall = TAU / times * 0.1875;
	float v = 1.0 - (eye.y / max(length(eye.xz), 0.001) - foot) / tall;
	if (v <= 0.0 || v >= 1.0) {
		return rgb;
	}
	vec4 form = textureLod(cloud_range, vec2(around * times + drift, clamp(v, 0.01, 0.99)), max(log2(times * 0.36), 0.0));
	vec2 lean = form.rg * 2.0 - 1.0;
	vec2 flat_way = normalize(eye.xz);
	vec3 sun = vec3(dot(sun_way.xz, vec2(-flat_way.y, flat_way.x)), sun_way.y, -dot(sun_way.xz, flat_way));
	vec3 outward = normalize(vec3(lean.x * 1.2, -lean.y * 1.2, sqrt(max(1.0 - dot(lean, lean), 0.05))));
	float side = air_side(eye.xz);
	float light = smoothstep(-0.5, 0.8, dot(outward, sun)) * mix(0.55, 1.08, form.b);
	vec3 cloud = mix(cloud_shade * mix(0.82, 1.02, form.b), cloud_lit, clamp(light, 0.0, 1.0)) * sky_strength;
	cloud += glow_tint * pow(max(dot(eye, sun_way), 0.0), 6.0) * (1.0 - form.a * form.b) * 0.5;
	// The haze lies thickest where the cloud sea meets the sky.
	veil = max(veil, 0.94 * (1.0 - smoothstep(0.0, 0.085, eye.y)));
	return mix(rgb, mix(cloud, air_horizon(eye.xz), clamp(veil + (v - 0.55) * 0.9, veil, 1.0)), form.a * solid);
}

float grain(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

vec3 star_field(vec3 way, float up) {
	vec3 at = way * 62.0;
	vec3 cell = floor(at);
	float luck = grain(cell);
	vec3 off = (vec3(grain(cell + 7.0), grain(cell + 13.0), grain(cell + 29.0)) - 0.5) * 0.5;
	float near = length(fract(at) - 0.5 - off);
	float size = mix(0.05, 0.13, fract(luck * 91.7));
	float twinkle = 0.75 + 0.25 * sin(air_time * (1.0 + fract(luck * 37.0) * 2.0) + luck * 60.0);
	vec3 tone = mix(vec3(0.75, 0.86, 1.0), vec3(1.0, 0.90, 0.78), fract(luck * 17.0));
	return tone * step(0.80, luck) * smoothstep(size, size * 0.25, near) * twinkle * smoothstep(0.05, 0.35, up);
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	float toward = max(dot(EYEDIR, sun_way), 0.0);
	float side = air_side(EYEDIR.xz);
	vec3 rgb = air_sky(EYEDIR);
	if (!AT_CUBEMAP_PASS) {
		if (stars > 0.0) {
			rgb += star_field(EYEDIR, up) * stars * 2.6;
			// Essence that drifts high above the islands.
			vec2 band = EYEDIR.xz / (up + 0.35);
			float veil = textureLod(sky_forms, vec2(band.x * 0.10 + air_time * 0.0008, band.y * 0.30), 1.5).b;
			veil *= smoothstep(0.35, 0.75, textureLod(sky_forms, band * 0.06 + 0.4, 2.0).r);
			rgb += mix(vec3(0.05, 0.42, 0.46), vec3(0.26, 0.16, 0.60), clamp(band.y * 0.4 + 0.5, 0.0, 1.0)) * veil * stars * stars * smoothstep(0.10, 0.45, up) * 0.55;
		}
		float disc = disc_share * mix(smoothstep(0.99930, 0.99975, toward) * 5.0, smoothstep(0.99840, 0.99862, toward) * 2.6, moon);
		rgb += sun_tint * (disc + pow(toward, 900.0) * 1.4);
	}

	// Thin wisps, high up.
	float level = clamp(log2(1.0 / (up + 0.10)) - 1.0, 0.0, 4.0);
	vec2 far_plane = EYEDIR.xz / (up + 0.22);
	float wisps = textureLod(sky_forms, far_plane * vec2(0.15, 0.17) + vec2(air_time * 0.00035, 0.2), level).b;
	wisps = smoothstep(0.50, 0.95, wisps) * smoothstep(0.10, 0.45, up) * 0.16;
	rgb = mix(rgb, mix(cloud_shade, cloud_lit, 0.35 + 0.55 * side) * sky_strength, wisps);

	// The main deck. It passes overhead and runs together at the horizon.
	vec2 plane = EYEDIR.xz / (up + 0.24) * 0.225;
	float turned = 0.0;
	if (storm > 0.0) {
		// The deck turns around a point straight above.
		float away = length(EYEDIR.xz) / (0.35 + up);
		turned = storm * (away * 0.95 - air_time * 0.030);
		plane = mat2(vec2(cos(turned), sin(turned)), vec2(-sin(turned), cos(turned))) * plane;
	}
	plane += vec2(air_time * 0.0009, air_time * 0.0004) + 0.17;
	vec4 heap = textureLod(cloud_deck, plane, max(level - 0.9, 0.0));
	vec4 small = textureLod(cloud_deck, plane * 3.1 + 0.31, max(level - 0.2, 0.0));
	// Heaps gather in flocks, with open sky between them.
	float flock = textureLod(sky_forms, plane * 0.30 + 0.13, level).r;
	float mass = heap.a * 0.44 + small.a * 0.24 + flock * 0.40;
	float edge = mix(0.80, 0.34, cloud_cover);
	float dense = smoothstep(edge, edge + 0.13, mass) * smoothstep(0.05, 0.22, up);
	float thin = 1.0 - smoothstep(edge + 0.04, edge + 0.24, mass);
	vec2 lean = (heap.rg * 2.0 - 1.0) + (small.rg * 2.0 - 1.0) * 0.45;
	lean = mat2(vec2(cos(turned), -sin(turned)), vec2(sin(turned), cos(turned))) * lean;
	// Seen from below: the side towards the sun and the thin edges are lit.
	float facing = dot(lean, normalize(sun_way.xz + vec2(0.0001, 0.0)));
	float light = clamp(0.40 + facing * 0.85 + thin * (0.35 + 0.25 * side) + (heap.b - 0.5) * 0.30, 0.0, 1.0);
	vec3 cloud = mix(cloud_shade * mix(0.84, 1.06, heap.b), cloud_lit, light) * sky_strength;
	cloud += glow_tint * pow(toward, 7.0) * thin * 0.75;
	cloud = mix(air_horizon(EYEDIR.xz), cloud, smoothstep(0.02, 0.30, up));
	rgb = mix(rgb, cloud, dense * 0.94);

	if (storm > 0.0) {
		float seam = 1.0 - smoothstep(0.0, 0.10, abs(heap.b - 0.30));
		rgb += null_vein * seam * seam * smoothstep(0.10, 0.42, up) * storm * 0.30;
	}

	// Ranges behind each other, each of them closer and clearer than the last.
	if (EYEDIR.y < 0.24 && EYEDIR.y > -0.12) {
		rgb = range_before(rgb, EYEDIR, 9.0, -0.020, 0.37 + air_time * 0.00003, 0.66, ranges * 0.85);
		rgb = range_before(rgb, EYEDIR, 6.0, -0.045, 0.12 + air_time * 0.00005, 0.44, ranges * 0.92);
		rgb = range_before(rgb, EYEDIR, 4.0, -0.115, 0.71 + air_time * 0.00008, 0.24, ranges * 0.96);
	}
	COLOR = rgb;
}
