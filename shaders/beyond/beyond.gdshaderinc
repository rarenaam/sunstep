// What all shaders of The Beyond share. TheBeyond sets the two globals.

// How far the magic has turned from violet to blue, how far the wave of the
// awakening has come in meters (below 0 without one), how strongly everything
// glows, and how close the visitor is to the circle, from 0 to 1.
global uniform vec4 awakening;
// A clock for the rain that can stand still, how much of the speed is left,
// how hard it rains, and how much of the lightning still shows.
global uniform vec4 rain_beat;

const vec2 MIDDLE = vec2(900.0, -900.0);
const vec3 VIOLET = vec3(0.60, 0.24, 1.0);
const vec3 PALE_VIOLET = vec3(0.86, 0.66, 1.0);
const vec3 BLUE = vec3(0.12, 0.62, 1.0);
const vec3 PALE_BLUE = vec3(0.70, 0.94, 1.0);

// Blue spreads from the circle outwards.
float awake_at(vec2 at) {
	return smoothstep(0.0, 0.35, awakening.x * 1.45 - length(at - MIDDLE) * 0.045);
}

vec3 magic_tint(vec2 at, float bright) {
	float blue = awake_at(at);
	return mix(mix(VIOLET, PALE_VIOLET, bright), mix(BLUE, PALE_BLUE, bright), blue);
}

// The light of the wave that runs over the island once.
float wave_at(vec2 at) {
	if (awakening.y < 0.0) {
		return 0.0;
	}
	float gap = awakening.y - length(at - MIDDLE);
	return exp(-abs(gap) * (gap > 0.0 ? 0.55 : 2.4)) * (1.0 - smoothstep(26.0, 44.0, awakening.y));
}

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

// Rings where drops land on flat water or wet stone. Gives a slope.
vec2 drop_rings(vec2 at, float size) {
	vec2 slope = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		vec2 p = at / size + float(layer) * vec2(0.37, 0.71);
		vec2 cell = floor(p);
		float luck = chance(cell + float(layer) * 17.0);
		float beat = rain_beat.x * (0.55 + 0.3 * luck) + luck * 9.0;
		float age = fract(beat);
		vec2 seat = 0.3 + 0.4 * vec2(chance(cell + floor(beat)), chance(cell - floor(beat) + 5.0));
		vec2 away = fract(p) - seat;
		float gap = length(away);
		float ring = sin((gap - age * 0.36) * 70.0) * exp(-pow((gap - age * 0.36) * 15.0, 2.0)) * (1.0 - age) * smoothstep(0.5, 0.3, gap);
		slope += away / max(gap, 0.01) * ring * step(luck, 0.25 + 0.75 * rain_beat.z);
	}
	return slope * rain_beat.z;
}

// One of the sixteen signs. UV runs from 0 to 1 over the sign.
float sign_at(sampler2D runes, float index, vec2 uv) {
	index = floor(mod(index, 16.0));
	uv = clamp(uv, 0.004, 0.996);
	return textureLod(runes, (vec2(mod(index, 4.0), floor(index * 0.25)) + uv) * 0.25, 0.0).r;
}

float sign_soft(sampler2D runes, float index, vec2 uv, float level) {
	index = floor(mod(index, 16.0));
	uv = clamp(uv, 0.02, 0.98);
	return textureLod(runes, (vec2(mod(index, 4.0), floor(index * 0.25)) + uv) * 0.25, level).r;
}
