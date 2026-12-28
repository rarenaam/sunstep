// The Astral Mark in all its forms. The ring has radius 1 and the outer circle
// radius 2.05. Returns premultiplied color.

uniform float dot_size = 0.4;
uniform float ring : hint_range(0.0, 1.0) = 0.0;
uniform float points : hint_range(0.0, 1.0) = 0.0;
uniform float star : hint_range(0.0, 1.0) = 0.0;
uniform float glow = 0.5;
uniform float bloom = 0.0;
uniform vec2 waves = vec2(1.0, 1.0);
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform vec3 core_tone = vec3(0.79, 0.97, 1.0);
uniform vec3 line_tone = vec3(0.31, 0.83, 1.0);
uniform vec3 halo_tone = vec3(0.24, 0.74, 1.0);

const float REACH = 2.05;

float mark_stroke(float gap, float width, float px) {
	return 1.0 - smoothstep(max(width - px * 0.5, 0.0), width + px * 0.6, abs(gap));
}

float mark_rhombus(vec2 q, vec2 half_size) {
	return (abs(q.x) / half_size.x + abs(q.y) / half_size.y - 1.0) * half_size.x * half_size.y / length(half_size);
}

// Zero along the jagged break through a damaged mark.
float mark_seam(vec2 q) {
	return q.x * 0.62 + q.y + (abs(fract(q.x * 0.9 + 0.2) - 0.5) - 0.25) * 0.62;
}

vec4 astral_mark(vec2 q, float px) {
	if (damage > 0.0) {
		// One half has slipped away from the other, and one point is gone.
		if (mark_seam(q) < 0.0) {
			q += vec2(0.30, -0.17) * damage;
		} else if (q.x > 1.05 && abs(q.y) < 0.5) {
			return vec4(0.0);
		}
	}
	float d = length(q);
	float core = 1.0 - smoothstep(dot_size - px * 0.5, dot_size + px * 0.7, d);
	float cover = ring * mark_stroke(d - 1.0, 0.055, px);
	if (points > 0.0) {
		vec2 a = abs(q);
		float along = max(a.x, a.y) - 1.0;
		float across = min(a.x, a.y);
		float tip = 1.03 * points;
		float belly = 0.37 * points;
		float width = 0.29 * points * (along < belly ? along / belly : (tip - along) / (tip - belly));
		cover = max(cover, (1.0 - smoothstep(-px * 0.5, px * 0.6, across - width)) * step(-0.02, along) * step(along, tip));
	}
	if (star > 0.0) {
		float lines = max(mark_stroke(mark_rhombus(q, vec2(0.79, REACH)), 0.03, px), mark_stroke(mark_rhombus(q, vec2(REACH, 0.79)), 0.03, px));
		float dashes = smoothstep(0.10, 0.16, abs(fract(atan(q.y, q.x) / TAU * 18.0) - 0.5) * 2.0 - 0.18);
		cover = max(cover, star * max(lines, mark_stroke(d - REACH, 0.04, px) * dashes));
	}
	vec3 tone = mix(line_tone, core_tone, core);
	cover = max(cover, core);
	float halo = pow(clamp(1.0 - d / 2.6, 0.0, 1.0), 1.8) * glow;
	// The light of a flare reaches much further than the mark itself.
	halo += bloom * (exp(-d * d * 0.55) + 0.45 * pow(clamp(1.0 - d / 5.6, 0.0, 1.0), 2.0));
	// Rings that run outward when the mark answers a move.
	for (int i = 0; i < 2; i++) {
		float t = waves[i];
		if (t < 1.0) {
			float width = 0.05 + 0.16 * t;
			halo += (1.0 - smoothstep(0.0, width + px, abs(d - mix(0.7, 5.6, t)))) * (1.0 - t) * 0.9;
		}
	}
	tone = mix(tone, core_tone, clamp(bloom * 0.8, 0.0, 1.0));
	halo = min(halo, 1.3);
	float veil = 1.0 - cover;
	return vec4(tone * cover + halo_tone * halo * veil, clamp(cover + halo * 0.72 * veil, 0.0, 1.0));
}
