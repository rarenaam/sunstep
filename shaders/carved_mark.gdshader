shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// A mark cut into old stone. It only shines while a living mark is near.

#include "res://shaders/astral_mark.gdshaderinc"

uniform float awake : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * 2.6;
	vec4 light = astral_mark(q, max(fwidth(q.x), fwidth(q.y)));
	float groove = smoothstep(0.55, 0.95, light.a);
	// The crack runs on through the stone.
	float crack = (1.0 - smoothstep(0.05, 0.10, abs(mark_seam(q)))) * smoothstep(2.6, 2.2, length(q));
	light *= 1.0 - crack;
	groove = max(groove, crack);
	vec4 cut = vec4(vec3(0.13, 0.17, 0.24) * groove * 0.8, groove * 0.8);
	vec4 shown = mix(cut, light + vec4(vec3(0.05, 0.10, 0.18), 1.0) * crack * 0.8, awake);
	ALBEDO = shown.rgb;
	ALPHA = shown.a;
}
