shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/center/centre_air.gdshaderinc"
// The nebula, on a sphere around the arena. Sharp stars twinkle on top of the
// painting, which is soft from up close.

uniform float unrest = 0.3;
varying vec3 way;

float speck(vec3 cell) {
	return fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

void vertex() {
	way = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 toward = normalize(way - CAMERA_POSITION_WORLD);
	vec3 color = textureLod(afterlight, centre_seat(toward), 0.0).rgb;
	color = pow(color, vec3(1.06)) * 1.10;
	vec3 grid = toward * 95.0;
	vec3 cell = floor(grid);
	float own = speck(cell);
	vec3 seat = vec3(speck(cell + 3.1), speck(cell + 5.7), speck(cell + 9.2)) * 0.6 + 0.2;
	float gap = length(fract(grid) - seat);
	float size = 0.05 + 0.06 * fract(own * 57.0);
	float star = step(0.93, own) * smoothstep(size, 0.0, gap) * (0.55 + 0.45 * sin(TIME * (0.6 + own * 2.0) + own * 400.0));
	color += mix(vec3(0.65, 0.80, 1.0), vec3(1.0, 0.86, 0.72), fract(own * 91.0)) * star * 0.95;
	ALBEDO = color * (1.0 + 0.10 * unrest);
}
