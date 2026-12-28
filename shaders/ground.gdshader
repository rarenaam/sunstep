shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
#include "res://shaders/essence_land.gdshaderinc"

uniform vec3 cliff_light : source_color = vec3(0.65, 0.59, 0.61);
uniform vec3 cliff_dark : source_color = vec3(0.565, 0.52, 0.585);
varying vec4 tint;
varying vec3 ground_position;
varying float upright;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float softened_grain(vec2 position) {
	vec2 cell = floor(position);
	vec2 ratio = smoothstep(vec2(0.0), vec2(1.0), fract(position));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), ratio.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), ratio.x), ratio.y);
}

void vertex() {
	tint = COLOR;
	ground_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	upright = NORMAL.y;
}

void fragment() {
	float soft_patches = softened_grain(ground_position.xz * 1.44) - 0.5;
	float grit = grain(floor(ground_position.xz * 14.0)) - 0.5;
	float sharpness = 1.0 - smoothstep(0.3, 0.9, length(fwidth(ground_position.xz * 14.0)));
	float detail = soft_patches * 0.063 + grit * 0.017 * sharpness;
	// Steep ground shows banded rock. The islands' undersides carry alpha 0 and
	// already have their own colors.
	float bands = sin(ground_position.y * 1.7 + sin(ground_position.x * 0.43 + ground_position.z * 0.5) * 1.7
		+ softened_grain(ground_position.xz * 0.8) * 1.6);
	vec3 rock = mix(cliff_dark, cliff_light, smoothstep(-0.35, 0.35, bands + soft_patches));
	// Broad vertical columns break up the layers.
	float column = softened_grain(vec2(ground_position.x + ground_position.z, ground_position.y * 0.13) * 0.62);
	rock *= mix(0.80, 1.06, smoothstep(0.32, 0.60, column));
	float steep = (1.0 - smoothstep(0.60, 0.72, upright + soft_patches * 0.10)) * step(0.5, tint.a);
	ALBEDO = mix(tint.rgb, rock, steep) * (1.0 + detail);
	ROUGHNESS = 0.95;
	if (living < 9000.0) {
		vec2 at = ground_position.xz;
		float rough = soft_patches * 2.4 + (softened_grain(at * 0.45) - 0.5) * 4.0;
		float lost = essence_lost(at, rough);
		// Cracks run through drained ground. Two noises keep them apart.
		vec2 bent = at * 0.62 + vec2(softened_grain(at * 0.9 + 7.0), softened_grain(at * 0.9 - 3.0)) * 1.5 + ground_position.y * 0.35;
		float seam = abs(softened_grain(bent) - 0.5);
		float crack = (1.0 - smoothstep(0.004, 0.035, seam)) * smoothstep(0.42, 0.62, softened_grain(at * 0.21 + 11.0));
		float beat = 0.72 + 0.28 * sin(TIME * 1.7 + at.x * 0.31 + at.y * 0.23);
		ALBEDO = mix(ALBEDO, essence_ash(ALBEDO) * (1.0 - crack * 0.5), lost);
		EMISSION = NULL_LIGHT * crack * lost * lost * beat * 0.85 + ESSENCE_LIGHT * essence_front(at, rough) * 0.42 * step(0.5, tint.a);
	}
}
