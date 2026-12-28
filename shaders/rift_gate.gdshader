shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// A rift somebody passes through: a torn opening in a flat sheet, with a tunnel
// of light behind it.

uniform float open : hint_range(0.0, 1.0) = 0.0;
uniform float power = 1.0;
// An opening somebody steps out of can be looked through from behind.
uniform float window : hint_range(0.0, 1.0) = 0.0;
uniform vec3 heart : source_color = vec3(0.90, 0.99, 1.0);
uniform vec3 glow : source_color = vec3(0.16, 0.62, 1.0);
uniform vec3 depths : source_color = vec3(0.05, 0.10, 0.36);

float saw(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	float turn = atan(p.y, p.x) / TAU;
	float tear = (saw(turn * 9.0 + 0.2) - 0.5) * 0.09 + (saw(turn * 23.0 - TIME * 0.15) - 0.5) * 0.05
		+ (saw(turn * 51.0 + floor(TIME * 9.0) * 0.31) - 0.5) * 0.02;
	float edge = open * (0.74 + tear);
	float inside = 1.0 - smoothstep(edge - 0.015, edge + 0.004, away);
	float rim = exp(-abs(away - edge) * 30.0) * smoothstep(0.0, 0.12, open);
	float halo = exp(-max(0.0, away - edge) * 6.5) * open;
	// Looking down a tunnel: the closer to the middle, the further away.
	float far = 0.32 / (away / max(edge, 0.05) + 0.10);
	float swirl = sin((turn * 5.0 + far * 0.9 - TIME * 0.7) * TAU) * 0.5 + 0.5;
	float rings = saw(far * 1.4 + TIME * 1.6 + swirl * 0.15);
	vec2 flow = vec2(turn * 64.0, far * 11.0 + TIME * 6.0);
	vec2 spark = fract(flow) - 0.5;
	float stars = step(0.90, fract(sin(dot(floor(flow), vec2(12.98, 78.23))) * 43758.5)) * smoothstep(0.34, 0.05, length(spark * vec2(1.0, 0.45)));
	vec3 tunnel = depths + glow * (0.22 + 0.45 * swirl * rings) + heart * (stars * 1.1 + smoothstep(1.6, 3.2, far) * 0.9);
	vec3 tint = mix(mix(glow, heart, rim), tunnel, inside * (1.0 - rim * 0.8));
	ALBEDO = tint * (1.0 + 0.9 * rim) * mix(1.0, 1.35, clamp(power - 1.0, 0.0, 1.0));
	ALPHA = clamp(max(inside * mix(1.0, 0.10 + 0.25 * smoothstep(0.55, 1.0, away / max(edge, 0.05)), window), rim + halo * 0.45 * power), 0.0, 1.0) * smoothstep(1.0, 0.86, away);
}
