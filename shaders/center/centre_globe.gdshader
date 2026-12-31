shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/center/centre_air.gdshaderinc"
// Great worlds, broken in pieces, very far away. COLOR.a is the part: 0 the
// surface, 1 the air along the breaks, 2 the dark inside.

uniform sampler2D orphan : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float unrest = 0.3;
varying flat int part;
varying vec3 place;
varying vec3 out_way;

void vertex() {
	part = int(COLOR.a * 255.0 + 0.5);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 outward = normalize(out_way);
	float day = smoothstep(-0.35, 0.8, dot(outward, sun_way));
	float edge = pow(1.0 - clamp(dot(outward, eye), 0.0, 1.0), 2.6);
	vec3 color;
	if (part == 0) {
		color = texture(orphan, UV).rgb * (0.75 + 1.5 * day) + vec3(0.20, 0.45, 1.0) * edge * (0.4 + 0.8 * day);
	} else if (part == 1) {
		color = vec3(0.24, 0.55, 1.0) * (0.75 + 0.35 * unrest + 0.2 * sin(TIME * 0.7 + place.y * 0.05));
	} else {
		color = vec3(0.020, 0.024, 0.075) + vec3(0.10, 0.22, 0.60) * edge * 0.4;
	}
	ALBEDO = mix(color, centre_glow(-eye), 0.16);
}
