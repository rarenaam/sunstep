shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// The top of the ritual platform: worn slabs with rings of signs cut into
// them. The signs light up one after the other.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D runes : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float radius = 5.4;
varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float line(float away, float where, float wide) {
	float soft = max(fwidth(away), 0.004);
	return 1.0 - smoothstep(wide - soft, wide + soft, abs(away - where));
}

// A ring of signs: how many, between which radii, and which one comes first.
vec2 ring_of_signs(float away, float turn, float count, float inner, float outer, float first, float pace) {
	float part = (away - inner) / (outer - inner);
	if (part < 0.0 || part > 1.0) {
		return vec2(0.0);
	}
	float step_at = turn * count;
	float cell = floor(step_at);
	float across = fract(step_at) - 0.5;
	float square = (outer - inner) * count / (TAU * (inner + outer) * 0.5);
	vec2 uv = vec2(across / square + 0.5, 1.0 - part);
	float shape = uv.x > 0.0 && uv.x < 1.0 ? sign_soft(runes, 4.0 + mod(cell * 5.0 + first, 12.0), uv, 1.0) : 0.0;
	float lit = fract(cell / count - TIME * pace);
	return vec2(shape, 0.35 + 1.1 * pow(lit, 5.0));
}

void fragment() {
	vec2 at = place.xz - MIDDLE;
	float away = length(at);
	float turn = atan(at.y, at.x) / TAU + 0.5;
	// Slabs in rings, each with its own tone.
	float band = away < 1.55 ? 0.0 : (away < 3.05 ? 1.0 : (away < 4.35 ? 2.0 : 3.0));
	float count = band < 0.5 ? 1.0 : (band < 1.5 ? 10.0 : (band < 2.5 ? 16.0 : 22.0));
	float slab = floor(turn * count + band * 0.37);
	float joint = band < 0.5 ? 1.0 : min(fract(turn * count + band * 0.37), 1.0 - fract(turn * count + band * 0.37)) * TAU * away / count;
	float gap = smoothstep(0.035, 0.012, joint);
	gap = max(gap, max(line(away, 1.55, 0.022), max(line(away, 3.05, 0.022), line(away, 4.35, 0.022))));
	float luck = chance(vec2(slab, band));
	vec2 uv = mat2(vec2(cos(luck * 6.0), sin(luck * 6.0)), vec2(-sin(luck * 6.0), cos(luck * 6.0))) * at * 0.55 + luck * 7.0;
	Layer stone = read_layer(craft_color, craft_relief, uv, 1.0, dFdx(at) * 0.55, dFdy(at) * 0.55);
	vec3 color = stone.color * vec3(0.110, 0.100, 0.150) * 2.0 * (0.75 + 0.5 * luck);
	float grime = soft_grain(at * 1.3);
	color *= 0.72 + 0.45 * grime;

	// What is cut into the stone.
	vec2 middle_uv = at / 1.42 * 0.5 + 0.5;
	float spin = TIME * 0.05;
	mat2 turned = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
	vec2 star = turned * (middle_uv - 0.5) + 0.5;
	float cut = away < 1.42 ? sign_soft(runes, 0.0, star, 0.6) : 0.0;
	float power = 0.65;
	vec2 inner = ring_of_signs(away, fract(turn + TIME * 0.004), 14.0, 1.80, 2.68, 1.0, 0.13);
	vec2 outer = ring_of_signs(away, fract(turn - TIME * 0.003 + 1.0), 30.0, 3.42, 4.10, 6.0, -0.09);
	float shape = max(cut, max(inner.x, outer.x));
	power = mix(power, inner.y, step(0.02, inner.x));
	power = mix(power, outer.y, step(0.02, outer.x));
	float lines = max(max(line(away, 1.66, 0.020), line(away, 2.84, 0.026)), max(line(away, 3.24, 0.016), line(away, 4.24, 0.030)));
	// Rays between the rings, and arcs that run around the outer one.
	float rays = abs(fract(turn * 8.0) - 0.5) * TAU * away / 8.0;
	lines = max(lines, smoothstep(0.028, 0.012, rays) * step(2.84, away) * step(away, 3.24));
	float arc = smoothstep(0.80, 1.0, fract(turn * 2.0 - TIME * 0.11));
	lines = max(lines * 0.75, line(away, 4.62, 0.035) * (0.25 + 1.3 * arc));
	float carved = smoothstep(0.42, 0.62, shape);
	float halo = smoothstep(0.05, 0.45, shape) * 0.22;

	float puddle = smoothstep(0.52, 0.66, soft_grain(at * 0.8 + 3.0) * 0.65 + (0.5 - stone.height) * 0.4 + 0.18) * (1.0 - gap);
	vec2 ring = drop_rings(place.xz, 0.45) * 0.9;
	vec3 normal = normalize(vec3(stone.slope.x * 0.9, 1.0, -stone.slope.y * 0.9));
	normal = normalize(mix(normal, vec3(ring.x, 1.0, ring.y), puddle));
	float wet = 0.55 + 0.35 * grime;
	color *= (1.0 - gap * 0.75) * (1.0 - carved * 0.5) * (1.0 - wet * 0.35);
	float strength = awakening.z * (0.75 + 0.65 * awakening.w);
	float breath = 0.88 + 0.12 * sin(TIME * 1.3 - away * 0.9);
	vec3 magic = magic_tint(place.xz, 0.15);
	vec3 hot = magic_tint(place.xz, 0.75);
	EMISSION = (mix(magic, hot, carved * 0.6) * carved * power * 1.9 + magic * halo * power + magic * lines * 1.25) * strength * breath
		+ mix(BLUE, PALE_BLUE, 0.4) * wave_at(place.xz) * (0.5 + stone.height);
	ALBEDO = color * air_footing(place);
	ROUGHNESS = mix(mix(stone.rough, 0.40, wet), 0.10, puddle);
	SPECULAR = mix(0.30, 0.42, puddle);
	AO = mix(1.0, stone.height, 0.4) * (1.0 - gap * 0.6);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
