shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_opaque, shadows_disabled;
// Ground that is only remembered. It carries whoever holds the lantern.

uniform vec3 tone : source_color = vec3(0.42, 0.74, 1.0);
uniform float presence : hint_range(0.0, 1.0) = 0.0;
uniform vec3 half_size = vec3(1.0, 0.2, 1.0);
varying vec3 at;
varying vec3 side;

void vertex() {
	at = VERTEX;
	side = NORMAL;
}

void fragment() {
	vec3 q = abs(at) / half_size;
	vec3 to_edge = (1.0 - q) * half_size;
	// Lines along the edges, as if somebody drew the stone from memory.
	vec3 n = abs(side);
	float rim = n.y > 0.7 ? min(to_edge.x, to_edge.z) : (n.x > 0.7 ? min(to_edge.y, to_edge.z) : min(to_edge.x, to_edge.y));
	float line = 1.0 - smoothstep(0.015, 0.075, rim);
	float inner = 1.0 - smoothstep(0.0, 0.45, rim);
	// A whole meadow drifts in larger patches than a single stone.
	vec2 patch = at.xz / max(1.0, half_size.x * 0.45);
	float drift = 0.5 + 0.5 * sin(patch.x * 5.0 + patch.y * 3.5 + TIME * 1.6) * sin(patch.y * 4.0 - patch.x * 2.0 - TIME * 1.1);
	ALBEDO = tone * (0.55 + 0.35 * drift + 1.1 * line);
	ALPHA = clamp((0.20 + 0.12 * drift + 0.22 * inner + 0.62 * line) * presence, 0.0, 1.0);
}
