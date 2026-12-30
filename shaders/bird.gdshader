shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A bird out of a memory. INSTANCE_CUSTOM.x says when it beats its wings.

uniform vec3 tone : source_color = vec3(0.62, 0.84, 1.0);
uniform float presence : hint_range(0.0, 1.0) = 1.0;

void vertex() {
	float beat = sin(TIME * (7.0 + INSTANCE_CUSTOM.y * 3.0) + INSTANCE_CUSTOM.x * 6.283);
	VERTEX.y += abs(VERTEX.x) * (0.22 + 0.62 * beat);
	VERTEX.x *= 1.0 - 0.18 * abs(beat);
}

void fragment() {
	ALBEDO = tone;
	ALPHA = 0.85 * presence;
}
