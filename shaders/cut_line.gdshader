shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The line along which the land is cut. UV.y runs up from the ground.

uniform vec3 tone : source_color = vec3(0.55, 0.82, 1.0);
uniform float power = 1.0;

void fragment() {
	float up = 1.0 - UV.y;
	float curtain = pow(1.0 - up, 3.0) * (0.55 + 0.45 * sin(UV.x * 210.0 + TIME * 9.0) * sin(UV.x * 77.0 - TIME * 6.0));
	float foot = smoothstep(0.075, 0.0, up);
	float ends = smoothstep(0.0, 0.12, UV.x) * smoothstep(1.0, 0.88, UV.x);
	ALBEDO = tone * (curtain * 0.42 + foot * 1.7) * ends * power;
}
