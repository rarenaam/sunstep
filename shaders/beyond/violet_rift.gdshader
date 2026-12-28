shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The violet rift: a whirl instead of a crack. The world bends around it, and
// a tunnel of light turns inside.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float power = 1.0;
uniform vec3 heart : source_color = vec3(0.97, 0.88, 1.0);
uniform vec3 glow : source_color = vec3(0.66, 0.26, 1.0);
uniform vec3 depths : source_color = vec3(0.09, 0.02, 0.22);

float chance(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float soft(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance(cell), chance(cell + vec2(1.0, 0.0)), f.x), mix(chance(cell + vec2(0.0, 1.0)), chance(cell + vec2(1.0)), f.x), f.y);
}

void fragment() {
	// An upright oval. Outside it the picture still bends.
	vec2 p = (UV * 2.0 - 1.0) * vec2(1.32, 1.0) * 1.28;
	float away = length(p);
	float turn = atan(p.y, p.x);
	float clock = TIME;
	float ragged = (soft(vec2(turn * 3.0 + clock * 0.5, clock * 0.7)) - 0.5) * 0.10 + (soft(vec2(turn * 9.0 - clock, 4.0)) - 0.5) * 0.05;
	float edge = open * (0.80 + ragged);
	// Arms of the whirl, tighter to the middle.
	float deep = away / max(edge, 0.04);
	float arms = turn * 2.0 + 5.5 * log(max(deep, 0.02)) + clock * 1.9;
	float grain = soft(vec2(arms * 1.6, deep * 5.0 - clock * 0.6)) * 0.6 + soft(vec2(arms * 3.7 + 9.0, deep * 11.0 - clock)) * 0.4;
	float ribbon = pow(0.5 + 0.5 * sin(arms), 2.2) * (0.35 + 0.9 * grain);
	float thin = pow(0.5 + 0.5 * sin(arms * 2.0 + 1.0 + grain * 3.0), 9.0);
	float inside = 1.0 - smoothstep(0.93, 1.0, deep);
	vec3 tunnel = depths * (0.4 + deep) + glow * (ribbon * 0.75 * smoothstep(0.05, 0.6, deep) + 0.10);
	tunnel += heart * (thin * 0.55 * smoothstep(0.1, 0.5, deep) + exp(-deep * 5.5) * 1.15);
	float star = step(0.965, chance(floor(vec2(arms * 6.0, deep * 16.0 - clock * 3.0))));
	tunnel += heart * star * 0.5 * smoothstep(0.9, 0.5, deep);
	float gap = away - edge;
	float rim = exp(-abs(gap) * 26.0) * smoothstep(0.0, 0.1, open);
	float halo = exp(-max(gap, 0.0) * 7.0) * open;
	// The air around it flows into the whirl.
	float pull = halo * step(0.0, gap) * smoothstep(1.26, 1.0, away);
	vec2 around = vec2(-p.y, p.x) / max(away, 0.05);
	vec2 bend = (around * 0.05 - normalize(p + 0.0001) * 0.035) * pull * (1.0 + 0.4 * sin(clock * 3.0 + away * 20.0));
	vec3 behind = textureLod(screen, SCREEN_UV + bend * vec2(1.0, -1.0) * clamp(4.0 / max(-VERTEX.z, 1.0), 0.0, 1.4), 0.0).rgb;
	vec3 light = glow * (halo * 0.5 * (0.6 + 0.6 * grain) + rim * 0.8) + heart * rim * 0.9;
	// The screen comes back as it was drawn, so it needs no second conversion.
	vec3 rgb = mix(behind + light * power * smoothstep(1.26, 0.9, away), tunnel * (0.8 + 0.35 * power) + light * power, inside);
	ALBEDO = rgb;
	// Right in front of the camera it would be all there is to see.
	ALPHA = smoothstep(1.27, 1.08, away) * smoothstep(0.0, 0.04, open) * smoothstep(2.0, 4.6, length(VERTEX));
}
