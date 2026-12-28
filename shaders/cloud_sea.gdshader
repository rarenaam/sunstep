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
	// Broad and soft: thick cloud scatters light around its billows.
	float light = clamp(0.42 + (h - ahead) * 2.1 + (h - 0.5) * 1.15, 0.0, 1.0);
	vec2 way = plan - CAMERA_POSITION_WORLD.xz;
	float side = air_side(way);
	vec3 rgb = air_cloud(smoothstep(0.12, 0.95, light), side);
	// The valleys between the billows glow a little on the side of the sun.
	rgb += glow_tint * pow(side, 6.0) * smoothstep(0.55, 0.25, h) * 0.10;
	// It runs into the horizon, wherever the eye is.
	float away = length(way);
	float edge_of_world = distance(plan, center) / radius;
	ALBEDO = mix(rgb, air_horizon(way), max(smoothstep(30.0, 430.0, away), smoothstep(0.50, 0.74, edge_of_world)));
}
