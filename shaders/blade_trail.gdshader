shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// What a swing leaves in the air: thin, short and brightest at the edge.
// UV.x is how fresh it is, UV.y goes from the grip to the tip.

uniform vec4 tint : source_color = vec4(0.62, 0.78, 1.0, 1.0);

void fragment() {
	float edge = smoothstep(0.15, 0.96, UV.y) * (1.0 - smoothstep(0.985, 1.0, UV.y));
	float fresh = clamp(UV.x, 0.0, 1.0);
	ALBEDO = tint.rgb * edge * fresh * fresh * 0.42;
}
