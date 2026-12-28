shader_type spatial;
render_mode diffuse_lambert, cull_disabled, specular_schlick_ggx;
#include "res://shaders/essence_land.gdshaderinc"

uniform vec3 deep_tint : source_color = vec3(0.075, 0.47, 0.62);
uniform vec3 shore_tint : source_color = vec3(0.36, 0.76, 0.68);
uniform vec3 reflected_sky : source_color = vec3(0.62, 0.84, 0.93);
uniform float flow_speed = 0.68;
varying vec2 river_world;
varying float dry;

void vertex() {
	dry = living < 9000.0 ? essence_lost((MODEL_MATRIX * vec4(VERTEX, 1.0)).xz, 0.0) : 0.0;
	// Meters across and along the stream, so the ripples follow every bend.
	river_world = UV2;
	VERTEX.y += sin(VERTEX.z * 1.6 - TIME * 1.8 + VERTEX.x * 0.7) * 0.013;
}

void fragment() {
	vec2 flow = river_world - vec2(TIME * 0.10, TIME * flow_speed);
	float small = sin(flow.y * 2.6 + sin(flow.x * 1.11 + flow.y * 0.35) * 1.7);
	float broad = sin(flow.x * 1.29 - flow.y * 0.60 + sin(flow.y * 0.41));
	float ripples = small * 0.55 + broad * 0.42;
	float shallows = smoothstep(0.30, 0.495, abs(UV.x - 0.5));
	vec3 hue = mix(deep_tint, shore_tint, shallows);
	float shimmer = cos(flow.x * 4.65 + flow.y * 3.1 + (small + broad) * 1.6);
	float glints = smoothstep(0.68, 0.96, ripples) * smoothstep(0.14, 0.83, shimmer);
	vec3 perturb = vec3(cos(flow.x * 2.2 + broad * 1.86) * 0.029, 0.0, sin(flow.y * 2.37 + small) * 0.044);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(perturb, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 3.0);
	float lace = sin(flow.y * 3.9 + UV.x * 19.0 + broad * 2.5);
	float foam = (1.0 - smoothstep(0.006, 0.025, abs(abs(UV.x - 0.5) - 0.382 + lace * 0.009)))
		* smoothstep(-0.2, 0.72, sin(flow.y * 2.8 + broad * 1.5));
	float crest = smoothstep(0.81, 0.98, sin(flow.y * 2.3 + broad * 1.28))
		* smoothstep(0.36, 0.98, sin(flow.x * 3.35 + flow.y * .64));
	ALBEDO = mix(hue, reflected_sky, fresnel * (0.32 + ripples * 0.09));
	ALBEDO += vec3(0.23, 0.29, 0.24) * (glints * 0.76 + foam * 0.56 + crest * 0.23);
	// Without its well the stream leaves a dull bed behind.
	ALBEDO = mix(ALBEDO, vec3(0.075, 0.062, 0.105) + 0.018 * broad, dry);
	ROUGHNESS = mix(0.24 + 0.10 * small, 0.95, dry);
	SPECULAR = 0.42 * (1.0 - dry);
}
