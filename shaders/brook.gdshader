shader_type spatial;
render_mode diffuse_burley, cull_disabled, specular_schlick_ggx, depth_draw_opaque;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Clear water: the bed shows near the shore, the sky on the rest. UV.x runs
// from bank to bank, UV2 counts meters across and along the stream.

uniform sampler2D water_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 deep_tint : source_color = vec3(0.075, 0.24, 0.33);
uniform vec3 shore_tint : source_color = vec3(0.26, 0.50, 0.47);
uniform float flow_speed = 0.62;
varying vec3 place;
varying float dry;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dry = living < 9000.0 ? essence_lost(place.xz, 0.0) : 0.0;
	VERTEX.y += sin(place.z * 1.6 - TIME * 1.8 + place.x * 0.7) * 0.013;
}

void fragment() {
	// Two sheets of ripples that slide over each other.
	vec2 slow = UV2 * vec2(0.21, 0.17) - vec2(TIME * 0.010, TIME * flow_speed * 0.17);
	vec2 fast = UV2 * vec2(0.47, 0.36) + vec2(TIME * 0.014, -TIME * flow_speed * 0.47) + 0.37;
	vec4 a = texture(water_relief, slow);
	vec4 b = texture(water_relief, fast);
	vec2 slope = (a.rg * 2.0 - 1.0) * 0.55 + (b.rg * 2.0 - 1.0) * 0.45;
	float height = a.b * 0.55 + b.b * 0.45;
	float bank = abs(UV.x - 0.5) * 2.0;
	float wander = (soft_grain(place.xz * 0.8) - 0.5) * 0.10 + (height - 0.5) * 0.10;
	float shallows = smoothstep(0.55, 0.98, bank + wander);
	vec3 water = mix(deep_tint, shore_tint, shallows * 0.85);
	water *= 0.78 + 0.44 * height;
	// Foam in a thin, broken line along the banks and on the fastest ripples.
	float lace = a.a * 0.6 + b.a * 0.4;
	float edge = smoothstep(0.80, 0.90, bank + wander) * (1.0 - smoothstep(0.93, 1.0, bank + wander));
	float foam = smoothstep(0.42, 0.62, lace + edge * 0.35) * (0.10 + 0.90 * edge);
	foam += smoothstep(0.74, 0.86, lace) * 0.30;
	foam = clamp(foam, 0.0, 1.0) * (1.0 - dry);
	vec3 color = mix(water, vec3(0.72, 0.80, 0.84), foam * 0.75);
	// Without its well the stream leaves a dull bed behind.
	ALBEDO = mix(color, vec3(0.075, 0.062, 0.105), dry);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(slope.x * 0.30, 0.0, slope.y * 0.30, 0.0)).xyz * (1.0 - dry));
	ROUGHNESS = mix(mix(0.07, 0.55, foam), 0.95, dry);
	SPECULAR = 0.62 * (1.0 - dry);
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALPHA = mix(mix(0.93, 0.34, shallows * (1.0 - grazing)) + foam * 0.5, 1.0, dry);
	ALPHA *= smoothstep(1.02, 0.95, bank);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
