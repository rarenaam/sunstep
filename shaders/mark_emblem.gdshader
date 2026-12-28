shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The mark on pages and panels.

#include "res://shaders/astral_mark.gdshaderinc"

uniform float span = 2.7;
uniform float shade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 q = (UV * 2.0 - 1.0) * span;
	// The light of a wave dies out before it reaches the edge of the picture.
	float inside = 1.0 - smoothstep(0.82, 1.0, length(q) / span);
	COLOR = astral_mark(q, max(fwidth(q.x), fwidth(q.y))) * shade * inside * COLOR.a;
}
