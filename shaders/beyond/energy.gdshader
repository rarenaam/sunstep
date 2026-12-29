shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// A stream of magic from the foot of this node to the end of its Y axis, on a
// sheet that turns to the eye. X holds the width.

instance uniform float seed = 0.0;
instance uniform float power = 1.0;
uniform float slack = 0.9;
varying vec3 place;
varying float near;

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[1].xyz;
	float part = VERTEX.y;
	float wide = length(MODEL_MATRIX[0].xyz);
	vec3 at = from + axis * part;
	at.y -= sin(part * PI) * slack;
	at += vec3(sin(TIME * 1.3 + part * 7.0 + seed), cos(TIME * 1.1 + part * 9.0 + seed), sin(TIME * 0.9 + part * 6.0 - seed)) * 0.10 * sin(part * PI);
	vec3 way = CAMERA_POSITION_WORLD - at;
	vec3 side = normalize(cross(axis, way) + vec3(0.0001));
	// A stream that hangs before the camera would hide everything.
	near = smoothstep(1.5, 7.0, length(way));
	place = at + side * VERTEX.x * wide;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	float across = abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - UV.y;
	float thread = exp(-pow((UV.x * 2.0 - 1.0 - 0.45 * sin(along * 16.0 - TIME * 4.0 + seed)) * 7.0, 2.0))
		+ exp(-pow((UV.x * 2.0 - 1.0 + 0.45 * sin(along * 13.0 - TIME * 3.1 + seed * 2.0)) * 8.0, 2.0)) * 0.8;
	float pulse = 0.35 + 1.5 * pow(fract(along * 1.5 - TIME * 0.55 + seed), 4.0);
	float haze = exp(-across * across * 5.0) * 0.20;
	vec3 rgb = magic_tint(place.xz, 0.45) * (thread * pulse * 0.75 + haze);
	ALBEDO = rgb * near * power * smoothstep(0.0, 0.08, along) * smoothstep(1.0, 0.92, along) * awakening.z * (0.6 + 0.6 * awakening.w);
}
