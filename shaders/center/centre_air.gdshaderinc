// The nebula around The Center, and how it lies over everything far away. The
// air takes its color from the very piece of sky behind a thing, so worlds sink
// into the light that surrounds them.

uniform sampler2D afterlight : source_color, filter_linear_mipmap, repeat_enable;

const float AIR_TURN = 0.0030;

vec2 centre_seat(vec3 way) {
	return vec2(atan(way.z, way.x) / 6.2831853 + 0.5 + air_time * AIR_TURN * 0.1, acos(clamp(way.y, -1.0, 1.0)) / 3.1415927);
}

// Soft light out of a direction, without stars.
vec3 centre_glow(vec3 way) {
	return textureLod(afterlight, centre_seat(way), 6.0).rgb;
}

vec4 centre_air(vec3 place, vec3 eye) {
	vec3 way = place - eye;
	float away = length(way);
	float veil = 1.0 - exp(-max(0.0, away - 60.0) * 0.0034);
	vec3 color = centre_glow(way / max(away, 0.001)) * 0.62 + vec3(0.010, 0.016, 0.040);
	return vec4(color, veil * 0.66);
}
