shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// The sea of clouds below the islands, lit by the sun of the moment.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform vec2 center;
uniform float radius = 860.0;
varying vec2 plan;

float height_at(vec2 p) {
	return textureLod(sky_forms, p * 0.0036 + vec2(TIME * 0.0005, 0.0), 1.0).r * 0.74
		+ textureLod(sky_forms, p * 0.0091 - vec2(0.0, TIME * 0.0008), 1.0).r * 0.26;
}

void vertex() {
	plan = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	VERTEX.y += (height_at(plan) - 0.5) * 21.0;
}

void fragment() {
	vec2 wide = plan * 0.0036 + vec2(TIME * 0.0005, 0.0);
	vec2 fine = plan * 0.0091 - vec2(0.0, TIME * 0.0008);
	vec2 edge = plan * 0.026 + vec2(TIME * 0.0011, 0.0);
	float h = texture(sky_forms, wide).r * 0.66 + texture(sky_forms, fine).r * 0.24 + texture(sky_forms, edge).g * 0.10;
	// Compare with the height towards the sun for soft, billowing light.
	vec2 sunward = normalize(sun_way.xz + vec2(0.0001, 0.0));
	float ahead = texture(sky_forms, wide + sunward * 0.016).r * 0.66 + texture(sky_forms, fine + sunward * 0.030).r * 0.24
		+ texture(sky_forms, edge + sunward * 0.05).g * 0.10;
	float light = clamp(0.44 + (h - ahead) * 3.4 + (h - 0.5) * 0.9, 0.0, 1.0);
	vec2 way = plan - CAMERA_POSITION_WORLD.xz;
	float side = air_side(way);
	vec3 deep = mix(cloud_dark * 0.80, cloud_dark * 1.35 + shade_tint * 0.10, smoothstep(0.0, 0.5, light));
	vec3 rgb = mix(deep, cloud_tint * (0.62 + 0.45 * side), smoothstep(0.38, 0.92, light));
	// The valleys between the billows glow a little on the side of the sun.
	rgb += glow_tint * pow(side, 6.0) * smoothstep(0.55, 0.25, h) * 0.16;
	float away = distance(plan, center) / radius;
	ALBEDO = mix(rgb, air_horizon(way), smoothstep(0.10, 0.74, away));
}
