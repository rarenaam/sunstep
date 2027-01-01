shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Water torn so fine that it floats.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
varying vec2 seat;
varying vec3 place;

void vertex() {
	seat = fract(vec2(INSTANCE_CUSTOM.x, float(INSTANCE_ID) * 0.37));
	float size = length(MODEL_MATRIX[0].xyz);
	mat4 turned = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * turned * mat4(vec4(size, 0.0, 0.0, 0.0), vec4(0.0, size, 0.0, 0.0), vec4(0.0, 0.0, size, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	place = MODEL_MATRIX[3].xyz;
}

void fragment() {
	float puff = texture(sky_forms, UV * 0.15 + seat).g;
	float solid = smoothstep(1.0, 0.05, length(UV * 2.0 - 1.0) + (0.5 - puff) * 0.9);
	vec3 light = shade_tint * 1.35 + sun_tint * 0.42 + vec3(0.03);
	light = mix(vec3(dot(light, vec3(0.3, 0.5, 0.2))) * 1.3, light, 0.40);
	ALBEDO = light * vec3(0.94, 0.99, 1.0);
	ALPHA = COLOR.a * solid * 0.62;
	// From below only the surface itself shows.
	ALPHA *= 1.0 - 0.9 * water_eye.x * step(water_eye.y - 0.3, place.y);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
