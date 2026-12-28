shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Pennants on a line: thin cloth that lets the sun through.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap, repeat_enable;
uniform vec4 cloth : source_color = vec4(0.91, 0.43, 0.24, 1.0);
varying vec3 place;

void vertex() {
	float space = MODEL_MATRIX[3].x * 0.53 + MODEL_MATRIX[3].z * 0.34;
	VERTEX.z += sin(TIME * 2.8 + UV.x * 5.0 + space) * UV.y * 0.14;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV * 0.42 + fract(MODEL_MATRIX[3].xz * 0.37);
	Layer weave = read_layer(craft_color, craft_relief, uv, 4.0, dFdx(uv), dFdy(uv));
	ALBEDO = cloth.rgb * weave.color * 1.7;
	BACKLIGHT = ALBEDO * 0.8;
	ROUGHNESS = 0.92;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
