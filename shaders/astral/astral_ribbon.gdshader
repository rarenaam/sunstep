shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The light that hands and feet leave behind. UV.x goes from now to a moment
// ago, UV.y across, and COLOR.a tells how much there is of it.

void fragment() {
	float across = abs(UV.y * 2.0 - 1.0);
	float body = exp(-across * across * 30.0) * 0.95 + exp(-across * across * 5.0) * 0.22 * (1.0 - across);
	vec3 rgb = mix(vec3(0.55, 0.92, 1.0), vec3(0.42, 0.22, 1.0), smoothstep(0.0, 0.7, UV.x));
	ALBEDO = rgb * body * pow(1.0 - UV.x, 1.4) * COLOR.a;
}
