shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A mark of which one half is gone: not broken but cut out, with a straight
// edge. Where it was, only something dark is left.

#include "res://shaders/astral_mark.gdshaderinc"

/// It lies on a back, so from the side there is nothing to see.
uniform float seen : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * 2.7;
	vec4 light = astral_mark(q, max(fwidth(q.x), fwidth(q.y)));
	// Seen from behind, the missing half is on the right.
	float side = q.x * 0.94 - q.y * 0.34;
	float kept = 1.0 - smoothstep(-0.03, 0.03, side);
	float beat = 0.86 + 0.14 * sin(TIME * 2.1);
	float scar = smoothstep(0.10, 0.0, abs(side)) * smoothstep(2.3, 1.7, length(q));
	vec4 dark = vec4(vec3(0.16, 0.06, 0.34) * light.a * 0.55, light.a * 0.55);
	vec4 shown = mix(dark, light * beat, kept);
	shown.rgb += vec3(0.42, 0.24, 0.95) * scar * 0.8;
	shown.a = max(shown.a, scar * 0.5);
	ALBEDO = shown.rgb * seen;
	ALPHA = shown.a * seen;
}
