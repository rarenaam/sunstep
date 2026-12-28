shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_opaque, cull_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Still, dark water that mirrors what stands around it. MirrorPool draws the
// mirror image. Without one the water shows the sky.

uniform sampler2D mirror : filter_linear_mipmap, repeat_disable;
uniform float mirrored : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D water_relief : filter_linear_mipmap, repeat_enable;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 at = place.xz;
	// COLOR holds the way the water flows, and how much.
	vec2 flow = (COLOR.rg * 2.0 - 1.0) * COLOR.b;
	vec4 a = texture(water_relief, at * 0.16 - flow * TIME * 0.25 + vec2(TIME * 0.006, 0.0));
	vec4 b = texture(water_relief, at * 0.41 - flow * TIME * 0.40 - vec2(0.0, TIME * 0.009));
	vec2 slope = ((a.rg + b.rg) - 1.0) * (0.022 + 0.22 * COLOR.b);
	vec2 rings = drop_rings(at, 0.55) + drop_rings(at + 7.3, 0.83) * 0.8;
	slope += rings * 0.10;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 normal = normalize(vec3(slope.x, 1.0, slope.y));
	float grazing = pow(1.0 - clamp(dot(normal, eye), 0.0, 1.0), 3.0);
	float shine = 0.42 + 0.58 * grazing;
	vec3 back = reflect(-eye, normal);
	back.y = abs(back.y);
	vec3 image = air_sky(back);
	if (mirrored > 0.0) {
		vec2 uv = vec2(SCREEN_UV.x, 1.0 - SCREEN_UV.y) + vec2(slope.x, -slope.y) * vec2(0.55, 0.9);
		float soft = 0.6 + 1.2 * COLOR.b;
		image = mix(image, textureLod(mirror, clamp(uv, 0.002, 0.998), soft).rgb, mirrored);
	}
	float foam = smoothstep(0.62, 0.80, a.a * 0.55 + b.a * 0.45) * COLOR.b;
	vec3 deep = vec3(0.075, 0.055, 0.150);
	ALBEDO = mix(deep * 0.5, vec3(0.62, 0.55, 0.78), foam * 0.6);
	EMISSION = image * shine * (1.0 - foam * 0.7)
		+ magic_tint(at, 0.3) * smoothstep(0.012, 0.05, length(rings)) * 0.05 * awakening.z
		+ mix(BLUE, PALE_BLUE, 0.3) * wave_at(at) * 0.7;
	ROUGHNESS = 0.08;
	SPECULAR = 0.35;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(slope.x * 2.0, 1.0, slope.y * 2.0)), 0.0)).xyz);
	ALPHA = clamp(0.72 + shine * 0.28 + foam, 0.0, 1.0);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
