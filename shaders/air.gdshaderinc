// The light and the weather of the moment, shared by every shader. All colors
// are linear and carry their strength. SkyMood sets them.

global uniform vec3 sun_way;
global uniform vec3 sun_tint;
global uniform vec3 shade_tint;
// The horizon, and the horizon where the sun is.
global uniform vec3 haze_tint;
global uniform vec3 glow_tint;
// The sky above the horizon and overhead.
global uniform vec3 middle_tint;
global uniform vec3 zenith_tint;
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
// The eye below the surface: from 0 to 1, and how high that water stands.
global uniform vec4 water_eye;
// Where the runner stands.
global uniform vec3 walker;

// Light for things without shading of their own, such as foam and mist.
vec3 air_light(float facing) {
	return shade_tint + sun_tint * facing;
}

// Soft shade below the runner, on top of the shadow of the sun. It thins out
// while they are in the air. 1 is open ground.
float air_footing(vec3 place) {
	float drop = walker.y - place.y;
	float spread = 0.62 + max(drop, 0.0) * 0.16;
	float near = length(place.xz - walker.xz) / spread;
	return 1.0 - 0.62 * exp(-near * near * 1.5) * smoothstep(3.2, 0.0, drop) * smoothstep(-0.55, -0.15, drop);
}

// 1 when looking along the ground towards the sun, 0 the other way.
float air_side(vec2 way) {
	// Rounding may take it a hair below zero, and pow() makes black dots of that.
	return max(dot(normalize(way + vec2(0.00001, 0.0)), normalize(sun_way.xz + vec2(0.00001, 0.0))) * 0.5 + 0.5, 0.0);
}

vec3 air_horizon(vec2 way) {
	float side = air_side(way);
	return mix(haze_tint, glow_tint, side * side * side);
}

// The open sky in a direction, without clouds.
vec3 air_sky(vec3 way) {
	float up = max(way.y, 0.0);
	float side = air_side(way.xz);
	vec3 rgb = mix(air_horizon(way.xz), middle_tint, smoothstep(0.02, 0.24 + 0.16 * side, up));
	rgb = mix(rgb, zenith_tint, smoothstep(0.16, 0.75, up));
	float toward = max(dot(way, sun_way), 0.0);
	return rgb + glow_tint * (pow(toward, 6.0) * 0.16 + pow(toward, 48.0) * 0.32);
}

// A cloud of the moment, from its shaded side at 0 to its lit side at 1. Both
// stay close to the horizon, so clouds belong to their sky.
vec3 air_cloud(float light, float side) {
	vec3 shade = mix(cloud_dark * 1.5, haze_tint, 0.62) * (0.92 + 0.10 * side);
	vec3 lit = mix(cloud_tint * (0.78 + 0.30 * side), mix(haze_tint, glow_tint, side * side), 0.42);
	return mix(shade, lit, light);
}

// The Compatibility renderer reads ALBEDO, EMISSION and the sky as sRGB, but
// takes FOG as it is. This makes one color look the same in both.
vec3 air_seen(vec3 rgb) {
	rgb = max(rgb, vec3(0.0));
	return mix(rgb / 12.92, pow((rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, rgb));
}

// The color everything sinks into below the surface. It is lighter near the top.
vec3 air_murk(float up) {
	vec3 light = shade_tint * 0.95 + sun_tint * 0.50 + vec3(0.02, 0.05, 0.07);
	return vec3(0.19, 0.76, 0.82) * dot(light, vec3(0.3, 0.45, 0.25)) * mix(0.55, 1.25, clamp(up * 0.5 + 0.5, 0.0, 1.0));
}

// What the air between the eye and a point adds, for FOG. Land far away takes
// on the color of the sky behind it, so it sinks into the distance.
vec4 air_haze(vec3 place, vec3 eye) {
	vec3 way = place - eye;
	float away = length(way);
	way /= max(away, 0.001);
	// Haze sinks: thick between the islands, thin above the hills.
	float middle = (place.y + eye.y) * 0.5;
	float thick = haze_traits.x * mix(1.0, 0.55, smoothstep(4.0, 34.0, middle)) * mix(1.0, 2.4, smoothstep(2.0, -30.0, middle));
	float veil = 1.0 - exp(-max(0.0, away - 6.0) * thick);
	float low = haze_traits.y * smoothstep(5.0, -0.8, place.y) * (1.0 - exp(-max(0.0, away - 8.0) * 0.030)) * 0.40;
	// The foot of an island hangs in the light above the clouds.
	vec3 color = air_sky(way);
	color = mix(color, color * 1.06 + shade_tint * 0.10, smoothstep(0.0, -22.0, place.y));
	float cover = min(1.0 - (1.0 - veil) * (1.0 - low), 0.94);
	if (water_eye.x > 0.0) {
		float wet = place.y < water_eye.y + 0.05 ? away : away * clamp((water_eye.y - eye.y) / max(place.y - eye.y, 0.001), 0.0, 1.0);
		float murk = 1.0 - exp(-wet * 0.17 - 0.10);
		color = mix(color, air_murk(way.y), water_eye.x);
		cover = mix(cover, murk, water_eye.x);
	}
	return vec4(air_seen(color), cover);
}
