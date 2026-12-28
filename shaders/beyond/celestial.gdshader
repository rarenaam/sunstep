shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Things in the sky far behind the clouds: a broken ring of the size of a
// mountain, a moon, and lightning. COLOR.r tells which one.

uniform sampler2D sky_forms : filter_linear_mipmap, repeat_enable;
uniform sampler2D runes : filter_linear_mipmap, repeat_disable;
uniform float bolt = 0.0;
uniform float bolt_seed = 0.0;
varying flat float kind;
varying vec3 way;

void vertex() {
	kind = COLOR.r;
	way = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float veil_at(vec2 uv, float speed) {
	return texture(sky_forms, uv * vec2(0.20, 0.30) + vec2(air_time * speed, 0.1)).r * 0.65 + texture(sky_forms, uv * vec2(0.55, 0.8) - vec2(air_time * speed * 1.6, 0.0)).g * 0.35;
}

// How far a place on the ring is from the pieces that broke off.
float soft_edge(float turn) {
	float a = min(abs(turn - 0.18), 1.0 - abs(turn - 0.18)) * 9.0;
	float b = min(abs(turn - 0.61), 1.0 - abs(turn - 0.61)) * 14.0;
	return min(min(a, b), 1.0) + (chance(vec2(floor(turn * 90.0), 3.0)) - 0.5) * 0.12;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	vec3 rgb = vec3(0.0);
	float clouds = smoothstep(0.30, 0.62, veil_at(UV * 2.2, 0.0011));
	if (kind < 0.25) {
		// The ring. Pieces of it are missing.
		float whole = smoothstep(0.30, 0.36, soft_edge(turn));
		float body = smoothstep(0.045, 0.030, abs(away - 0.80));
		float rim = exp(-abs(abs(away - 0.80) - 0.040) * 120.0);
		float inner = exp(-abs(away - 0.70) * 170.0) * 0.6;
		float cell = turn * 40.0 + air_time * 0.05;
		float mark = sign_soft(runes, 4.0 + mod(floor(cell) * 5.0, 12.0), vec2(fract(cell), (away - 0.765) / 0.07), 2.0) * step(0.765, away) * step(away, 0.835);
		float glow = exp(-abs(away - 0.80) * 9.0) * 0.20;
		float run = 0.6 + 0.9 * pow(fract(turn * 2.0 - air_time * 0.03), 6.0);
		rgb = mix(VIOLET, PALE_VIOLET, 0.35) * ((rim * 0.75 + body * 0.10 + mark * 0.7) * whole * run + inner * run + glow);
		rgb = mix(rgb, mix(BLUE, PALE_BLUE, 0.4) * dot(rgb, vec3(0.4)), awakening.x * 0.75);
		rgb *= mix(0.16, 1.0, clouds) * 0.95;
	} else if (kind < 0.75) {
		// The moon, pale and too large.
		float disc = smoothstep(0.62, 0.61, away);
		vec3 ball = vec3(p / 0.62, sqrt(max(0.0, 1.0 - dot(p, p) / 0.3844)));
		float seas = texture(sky_forms, ball.xy * 0.16 + ball.z * 0.05 + 0.3).r;
		float pits = texture(sky_forms, ball.xy * 0.52 + 0.7).g;
		float lit = clamp(dot(ball, normalize(vec3(-0.55, -0.35, 0.75))), 0.0, 1.0);
		rgb = mix(vec3(0.50, 0.28, 0.78), vec3(0.98, 0.80, 1.0), smoothstep(0.30, 0.65, seas * 0.7 + pits * 0.3)) * disc * (0.12 + 0.55 * lit);
		rgb += vec3(0.42, 0.20, 0.72) * exp(-max(0.0, away - 0.60) * 7.0) * 0.45 * (1.0 - disc);
		rgb *= mix(0.32, 1.0, clouds);
	} else {
		// A bolt that branches, and the clouds it lights from inside.
		float y = UV.y;
		float bend = 0.0;
		float size = 0.30;
		float pitch = 3.0;
		for (int i = 0; i < 5; i++) {
			float cell = y * pitch + bolt_seed * 13.0;
			float from = chance(vec2(floor(cell), bolt_seed + float(i))) - 0.5;
			float to = chance(vec2(floor(cell) + 1.0, bolt_seed + float(i))) - 0.5;
			bend += mix(from, to, fract(cell)) * size;
			size *= 0.52;
			pitch *= 2.1;
		}
		float gap = abs(p.x - bend);
		float side = abs(p.x - bend - (y - 0.35) * 0.55 - bend * 0.7);
		float reach = smoothstep(0.0, 0.05, y) * smoothstep(0.98, 0.6, y);
		float core = exp(-gap * 150.0) * 2.6 + exp(-gap * 24.0) * 0.35;
		core += (exp(-side * 200.0) * 1.2) * step(0.35, y) * smoothstep(0.75, 0.4, y);
		float puff = exp(-dot(p * vec2(1.3, 1.1) - vec2(0.0, -0.5), p * vec2(1.3, 1.1) - vec2(0.0, -0.5)) * 3.0) * (0.35 + 0.9 * clouds);
		rgb = vec3(0.78, 0.55, 1.0) * (core * reach + puff * 0.55) * bolt * smoothstep(1.0, 0.8, abs(p.x));
	}
	// Whatever stands low sinks into the haze.
	vec3 look = normalize(way - CAMERA_POSITION_WORLD);
	ALBEDO = rgb * smoothstep(-0.02, 0.13, look.y);
}
