// The light and the weather of the moment, shared by every shader. All colors
// are linear and carry their strength. SkyMood sets them.

global uniform vec3 sun_way;
global uniform vec3 sun_tint;
global uniform vec3 shade_tint;
// The horizon, and the horizon where the sun is.
global uniform vec3 haze_tint;
global uniform vec3 glow_tint;
global uniform vec3 cloud_tint;
global uniform vec3 cloud_dark;
// How much haze per meter, and mist close to the ground.
global uniform vec3 haze_traits;
// Dew and the last shower, from 0 to 1.
global uniform float dampness;
// How bright lanterns and windows burn, from 0 to 1.
global uniform float lamp_glow;
// How much flowers and fireflies shine by themselves, from 0 to 1.
global uniform float night_glow;
// Seconds, for the sky: TIME would redraw its reflections every frame.
global uniform float air_time;

// Light for things without shading of their own, such as foam and mist.
vec3 air_light(float facing) {
	return shade_tint + sun_tint * facing;
}

// 1 when looking along the ground towards the sun, 0 the other way.
float air_side(vec2 way) {
	return dot(normalize(way + vec2(0.00001, 0.0)), normalize(sun_way.xz + vec2(0.00001, 0.0))) * 0.5 + 0.5;
}

vec3 air_horizon(vec2 way) {
	float side = air_side(way);
	return mix(haze_tint, glow_tint, side * side * side);
}

// What the air between the eye and a point adds, for FOG.
vec4 air_haze(vec3 place, vec3 eye) {
	vec3 way = place - eye;
	float away = length(way);
	// Haze sinks: thick between the islands, thin above the hills.
	float middle = (place.y + eye.y) * 0.5;
	float thick = haze_traits.x * mix(1.0, 0.45, smoothstep(2.0, 26.0, middle)) * mix(1.0, 2.6, smoothstep(2.0, -30.0, middle));
	float veil = 1.0 - exp(-max(0.0, away - 3.0) * thick);
	float low = haze_traits.y * smoothstep(5.0, -0.8, place.y) * (1.0 - exp(-max(0.0, away - 6.0) * 0.035)) * 0.55;
	// The glow of the horizon stays at the horizon. Closer by, haze is shade.
	float side = air_side(way.xz);
	vec3 color = mix(haze_tint * 0.72, air_horizon(way.xz), smoothstep(30.0, 260.0, away) * (0.4 + 0.6 * side));
	return vec4(color, clamp(1.0 - (1.0 - veil) * (1.0 - low), 0.0, 1.0));
}
