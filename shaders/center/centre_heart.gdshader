shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/center/centre_air.gdshaderinc"
// The crystal in the middle of everything. It looks deep without being
// see-through: three layers of old light lie behind every facet and slide past
// each other. COLOR.a is the part: 0 and 1 facets, 2 veins, 3 the crown of
// light, 4 the very middle.

uniform sampler2D striae : filter_linear_mipmap, repeat_enable;
uniform float unrest = 0.3;
// Loose splinters turn around their own middle (CUSTOM0).
uniform bool loose = false;
varying flat int part;
varying vec3 tint;
varying vec3 place;
varying vec3 seat;
varying vec3 out_way;

void vertex() {
	part = int(COLOR.a * 255.0 + 0.5);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	if (loose) {
		float own = CUSTOM0.w * 2.39996;
		float speed = 0.30 + 0.10 * fract(own);
		float turn = 0.22 * sin(TIME * speed + own);
		vec3 arm = VERTEX - CUSTOM0.xyz;
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		arm.xz = spin * arm.xz;
		NORMAL.xz = spin * NORMAL.xz;
		vec3 out_there = CUSTOM0.xyz * (1.0 + 0.035 * sin(TIME * speed * 1.7 + own * 3.0) + 0.10 * unrest * (0.5 + 0.5 * sin(TIME * 1.1 + own)));
		VERTEX = out_there + arm;
	}
	seat = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 outward = normalize(out_way);
	float facing = clamp(dot(outward, eye), 0.0, 1.0);
	float beat = pow(0.5 + 0.5 * sin(TIME * (1.1 + 1.3 * unrest) - place.y * 0.16), 2.0);
	if (part >= 2) {
		float flow = 0.6 + 0.4 * sin(place.y * 1.7 - TIME * 3.2);
		vec3 hot = part == 4 ? vec3(0.62, 0.95, 1.0) * 1.9 : (part == 3 ? vec3(0.10, 0.70, 1.0) * 1.35 : vec3(0.03, 0.60, 1.0) * (0.9 + 0.8 * flow));
		ALBEDO = tint * 0.4;
		EMISSION = hot * (0.75 + 0.45 * beat + 0.45 * unrest);
		ROUGHNESS = 0.25;
	} else {
		// Bent by the facet, the eye looks on into the stone.
		vec3 inward = refract(-eye, outward, 0.62);
		float deep = 0.0;
		float fine = 0.0;
		for (int i = 1; i <= 3; i++) {
			vec3 p = place + inward * float(i) * 1.15;
			vec2 uv = vec2(p.x + p.z * 0.73, p.y * 0.42 + float(i) * 3.1) * 0.085;
			float line = texture(striae, uv).r;
			deep += smoothstep(0.34, 0.95, line) / float(i);
			fine += smoothstep(0.80, 0.96, line) / float(i);
		}
		// Brightest where the heart is close behind.
		float core = exp(-dot(place.xz - MODEL_MATRIX[3].xz, place.xz - MODEL_MATRIX[3].xz) * 0.035);
		float edge = pow(1.0 - facing, 3.0);
		vec3 clear = mix(vec3(0.02, 0.52, 0.92), vec3(0.30, 0.22, 0.95), smoothstep(0.35, 0.75, soft_grain(seat.xy * 0.33 + seat.z * 0.4)) * 0.55);
		ALBEDO = tint * (0.30 + 0.45 * deep);
		EMISSION = clear * (0.16 + 0.42 * deep) * (0.65 + 0.9 * core) * (0.8 + 0.35 * beat)
			+ vec3(0.25, 0.85, 1.0) * fine * (0.22 + 0.5 * core) * (0.7 + 0.6 * beat + 0.8 * unrest)
			+ centre_glow(reflect(-eye, outward)) * (0.18 + 0.85 * edge)
			+ vec3(0.12, 0.62, 1.0) * edge * 0.40;
		if (part == 1) {
			EMISSION *= 1.30;
		}
		METALLIC = 0.10;
		ROUGHNESS = 0.12;
	}
	SPECULAR = 0.8;
	FOG = vec4(0.0);
}
