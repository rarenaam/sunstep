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
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

// Stars on the sides of a cube around the eye. `fine` is the number of places
// across one side, `share` how many of them hold a star, `wide` its size in
// places and `layer` keeps one set apart from the next.
vec3 stars_at(vec3 way, float fine, float share, float wide, float layer, float halo) {
	vec3 a = abs(way);
	float face;
	vec2 at;
	if (a.x >= a.y && a.x >= a.z) {
		face = sign(way.x);
		at = way.yz / a.x;
	} else if (a.y >= a.z) {
		face = 2.0 * sign(way.y);
		at = way.xz / a.y;
	} else {
		face = 3.0 * sign(way.z);
		at = way.xy / a.z;
	}
	at = at * fine * 0.5;
	vec3 seed = vec3(floor(at) + 211.0, face * 7.0 + layer * 31.0 + 97.0);
	float luck = grain(seed);
	if (luck > share) {
		return vec3(0.0);
	}
	float bright = grain(seed + 17.0);
	bright = 0.22 + 0.78 * bright * bright * bright;
	vec2 off = fract(at) - 0.5 - (vec2(grain(seed + 41.0), grain(seed + 73.0)) - 0.5) * 0.55;
	float away = length(off) / wide;
	float core = exp(-away * away * 2.2);
	// The brightest ones have a soft glow and four faint rays.
	float shine = halo * bright * bright * (0.10 * exp(-away * 0.9) + 0.16 * exp(-abs(off.x * off.y) / (wide * wide) * 9.0 - away * 0.75));
	float warm = grain(seed + 109.0);
	vec3 tone = mix(mix(vec3(0.62, 0.77, 1.0), vec3(1.0), smoothstep(0.0, 0.55, warm)), vec3(1.0, 0.74, 0.50), smoothstep(0.78, 1.0, warm));
	float flicker = 1.0 + (0.10 + 0.28 * halo) * sin(air_time * (1.3 + warm * 2.6) + luck * 900.0);
	return tone * bright * (core + shine) * flicker * smoothstep(0.5, 0.42, max(abs(off.x), abs(off.y)));
}

vec3 star_field(vec3 way) {
	// The river of stars: a band across the sky, with dark lanes in it.
	const vec3 ACROSS = vec3(0.545, 0.480, -0.687);
	vec3 right = normalize(cross(ACROSS, vec3(0.0, 1.0, 0.0)));
	vec3 ahead = cross(ACROSS, right);
	float off = dot(way, ACROSS);
	vec2 river = vec2(atan(dot(way, right), dot(way, ahead)) / TAU, off);
	float rough = textureLod(sky_forms, river * vec2(3.0, 1.1), 1.0).r;
	float fine = textureLod(sky_forms, river * vec2(8.0, 3.1) + 0.37, 1.0).r;
	float body = exp(-pow((off + (rough - 0.5) * 0.16) * 4.6, 2.0));
	float lane = smoothstep(0.34, 0.66, rough * 0.55 + fine * 0.45 + 0.22 * smoothstep(0.0, 0.20, abs(off + 0.03)));
	float milk = body * mix(0.22, 1.0, lane) * (0.55 + 0.75 * fine);
	vec3 rgb = mix(vec3(0.16, 0.27, 0.62), vec3(0.62, 0.52, 0.70), body * lane) * milk * 0.36;

	rgb += stars_at(way, 230.0, 0.16 + 0.40 * milk, 0.24, 1.0, 0.0) * (0.50 + 0.25 * milk);
	rgb += stars_at(way, 96.0, 0.14, 0.145, 2.0, 0.0) * 1.15;
	rgb += stars_at(way, 30.0, 0.13, 0.065, 3.0, 1.0) * 2.6;

	// Once in a while one falls.
	float turn = floor(air_time / 11.0);
	float since = fract(air_time / 11.0) * 11.0;
	if (since < 0.9) {
		float round = grain(vec3(turn, 3.0, 5.0)) * TAU;
		float high = 0.45 + 0.5 * grain(vec3(turn, 11.0, 2.0));
		vec3 start = normalize(vec3(cos(round), high, sin(round)));
		vec3 path = normalize(cross(start, vec3(0.3, 1.0, 0.2)) - vec3(0.0, 0.45, 0.0));
		float gone = since * 0.55;
		float along = dot(way - start, path);
		float beside = length(way - start - path * along);
		float trail = smoothstep(gone - 0.20, gone, along) * step(along, gone);
		rgb += vec3(0.85, 0.93, 1.0) * trail * trail * smoothstep(0.0022, 0.0004, beside) * sin(since / 0.9 * PI) * 1.6;
	}
	return rgb;
}

// Darker plains and a little shade at the rim.
float moon_face(vec3 way) {
	vec3 right = normalize(cross(sun_way, vec3(0.0, 1.0, 0.0)));
	vec2 at = vec2(dot(way, right), dot(way, cross(right, sun_way))) / 0.0566;
	float plains = textureLod(sky_forms, at * 0.16 + vec2(0.31, 0.62), 2.0).r;
	return mix(0.66, 1.0, smoothstep(0.38, 0.62, plains)) * (1.0 - 0.28 * dot(at, at));
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	float toward = max(dot(EYEDIR, sun_way), 0.0);
	float side = air_side(EYEDIR.xz);
	vec3 rgb = air_sky(EYEDIR);
	if (!AT_CUBEMAP_PASS) {
		if (stars > 0.0) {
			// They drown in the haze below and in the light of the moon.
			float open = smoothstep(0.03, 0.34, up) * (1.0 - 0.75 * moon * pow(toward, 14.0));
			rgb += star_field(EYEDIR) * stars * open;
		}
		float disc = disc_share * mix(smoothstep(0.99930, 0.99975, toward) * 5.0, smoothstep(0.99840, 0.99862, toward) * moon_face(EYEDIR) * 4.4, moon);
		rgb += sun_tint * (disc + pow(toward, 900.0) * 1.4);
	}

	// Thin wisps, high up.
	float level = clamp(log2(1.0 / (up + 0.10)) - 1.0, 0.0, 4.0);
	vec2 far_plane = EYEDIR.xz / (up + 0.22);
	float wisps = textureLod(sky_forms, far_plane * vec2(0.15, 0.17) + vec2(air_time * 0.00035, 0.2), level).b;
	wisps = smoothstep(0.50, 0.95, wisps) * smoothstep(0.10, 0.45, up) * 0.16 * (1.0 - 0.75 * stars);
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
