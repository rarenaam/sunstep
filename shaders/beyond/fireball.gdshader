shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, blend_premul_alpha, fog_disabled;
// Everything that burns about a Fireball, on cards that turn to the eye.
// COLOR.r tells which part: 0 the ball, 0.25 the trail, 0.5 the flash and the
// ring of an impact, 0.75 the glow around a hand, 1 the ring of a wide blast
// that runs out over the ground.

// The ring in the air around an impact.
uniform float hoop = 1.0;
uniform float power = 1.0;
uniform float age = 0.0;
uniform float seed = 0.0;
// Fire out of the Astral Form burns blue.
uniform float astral = 0.0;
// The way it flies, with the length of the trail.
uniform vec3 way = vec3(0.0, 0.0, 1.0);
varying float part;

float chance3(vec2 cell) {
	return fract(sin(dot(cell, vec2(41.31, 289.17))) * 45758.5453);
}

float soft(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(chance3(cell), chance3(cell + vec2(1.0, 0.0)), f.x), mix(chance3(cell + vec2(0.0, 1.0)), chance3(cell + vec2(1.0)), f.x), f.y);
}

float cloudy(vec2 p) {
	return soft(p) * 0.55 + soft(p * 2.1 + 7.0) * 0.30 + soft(p * 4.3 + 3.0) * 0.15;
}

// From smoke-red over orange to white-yellow.
vec3 heat(float t) {
	if (astral > 0.5) {
		return mix(mix(vec3(0.16, 0.04, 0.62), vec3(0.10, 0.62, 1.9), smoothstep(0.0, 0.45, t)), vec3(1.3, 2.3, 2.9), smoothstep(0.45, 1.0, t));
	}
	return mix(mix(vec3(0.55, 0.05, 0.01), vec3(1.5, 0.34, 0.04), smoothstep(0.0, 0.45, t)), vec3(2.6, 1.55, 0.55), smoothstep(0.45, 1.0, t));
}

void vertex() {
	part = COLOR.r;
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 eye = normalize(CAMERA_POSITION_WORLD - at);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 place;
	if (part > 0.15 && part < 0.35) {
		vec3 side = normalize(cross(way, eye) + vec3(0.0001));
		place = at + side * VERTEX.x * size - way * VERTEX.y;
	} else if (part > 0.9) {
		// Flat over the ground, a little towards the eye so grass does not eat it.
		place = at + vec3(VERTEX.x, 0.0, VERTEX.y) * size + eye * 0.35;
	} else {
		vec3 right = INV_VIEW_MATRIX[0].xyz;
		vec3 up = INV_VIEW_MATRIX[1].xyz;
		place = at + (right * VERTEX.x + up * VERTEX.y) * size + eye * size * 0.2;
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float away = length(p);
	vec3 rgb = vec3(0.0);
	float cover = 0.0;
	if (part < 0.15) {
		// The skin of the ball boils outwards.
		float turn = atan(p.y, p.x);
		float boil = cloudy(vec2(turn * 2.2 + seed, away * 3.5 - TIME * 3.2)) - 0.5;
		boil += (cloudy(p * 5.0 + vec2(seed, TIME * 2.6)) - 0.5) * 0.8;
		float edge = 0.52 + boil * 0.24;
		float body = smoothstep(edge, edge - 0.16, away);
		float hot = clamp(1.15 - away / 0.62 + boil * 0.7, 0.0, 1.0);
		rgb = heat(hot) * body;
		// The heart is the light of the mark.
		float heart = smoothstep(0.25 + 0.03 * sin(TIME * 31.0), 0.08, away);
		rgb = mix(rgb, vec3(0.45, 1.7, 3.2), heart * 0.9);
		rgb += vec3(2.6, 3.0, 3.2) * smoothstep(0.13, 0.02, away);
		cover = body;
		rgb += (astral > 0.5 ? vec3(0.10, 0.42, 1.2) : vec3(1.0, 0.30, 0.06)) * exp(-away * 4.2) * 0.55 * smoothstep(1.0, 0.6, away);
	} else if (part < 0.35) {
		float along = UV.y;
		float flow = along * 3.0 - TIME * 5.5;
		float curl = (cloudy(vec2(p.x * 0.8 + seed, flow)) - 0.5) * (0.15 + 1.1 * along);
		float wide = 0.66 * pow(1.0 - along, 0.75) * smoothstep(-0.02, 0.10, along + 0.03);
		float gap = wide - abs(p.x + curl);
		float lick = cloudy(vec2(p.x * 3.0 + seed * 2.0, along * 5.0 - TIME * 7.0));
		float body = smoothstep(0.0, 0.22, gap + (lick - 0.55) * 0.5 * smoothstep(0.0, 0.5, along));
		rgb = heat(clamp(gap * 1.9 + 0.45 - along * 0.75, 0.0, 1.0)) * body;
		// Smoke hangs where the flames end.
		float smoke = cloudy(vec2(p.x * 2.0 - seed, along * 3.0 - TIME * 2.0));
		float veil = smoothstep(0.35, 0.8, smoke) * smoothstep(0.25, 0.65, along) * smoothstep(1.0, 0.75, along) * (1.0 - abs(p.x));
		cover = clamp(body * (1.0 - along) * 0.85 + veil * 0.34, 0.0, 1.0);
		rgb += vec3(0.05, 0.035, 0.07) * veil;
	} else if (part < 0.65) {
		float t = age;
		float turn = atan(p.y, p.x);
		// A flash, a ball of flames that tears apart, and a ring of blue.
		rgb += (astral > 0.5 ? vec3(1.1, 1.9, 2.6) : vec3(2.6, 1.7, 0.9)) * exp(-away * (4.0 + t * 22.0)) * (1.0 - smoothstep(0.0, 0.45, t)) * smoothstep(1.0, 0.7, away);
		float reach = 0.62 * (1.0 - pow(1.0 - t, 3.0));
		float torn = cloudy(vec2(turn * 2.5 + seed, away * 4.0 - t * 4.0)) * 0.6 + cloudy(p * 6.0 + seed) * 0.4;
		float body = smoothstep(reach, reach - 0.22, away + (torn - 0.5) * 0.35) * smoothstep(t * 1.25 - 0.22, t * 1.25 + 0.12, torn);
		rgb += heat(clamp(1.1 - t * 1.6 + (torn - 0.5) * 0.9 - away * 0.35, 0.0, 1.0)) * body;
		float ring = exp(-pow((away - 0.18 - reach * 1.15) * 26.0, 2.0)) * (1.0 - smoothstep(0.10, 0.6, t));
		rgb += vec3(0.25, 1.1, 2.4) * ring * hoop;
		float smoke = smoothstep(0.45, 0.8, torn) * smoothstep(0.8, 0.3, away) * smoothstep(0.15, 0.5, t) * (1.0 - smoothstep(0.55, 1.0, t));
		rgb += vec3(0.045, 0.035, 0.06) * smoke;
		cover = clamp(body * (1.0 - t) + smoke * 0.45, 0.0, 1.0);
	} else if (part > 0.9) {
		float t = age;
		float turn = atan(p.y, p.x);
		float reach = 0.89 * (1.0 - pow(1.0 - min(t * 1.5, 1.0), 2.5));
		float torn = cloudy(vec2(turn * 5.0 + seed, away * 7.0 - t * 5.0));
		float gap = away - reach + (torn - 0.5) * 0.10;
		// A sharp front, with flames that lie down behind it.
		float front = exp(-pow(max(gap, 0.0) * 34.0, 2.0)) * exp(-pow(min(gap, 0.0) * 9.0, 2.0));
		float bed = smoothstep(reach + 0.02, reach - 0.35, away) * smoothstep(0.40 + t * 0.5, 0.75 + t * 0.4, torn);
		float fade = 1.0 - smoothstep(0.35, 1.0, t);
		rgb = heat(0.55 + 0.45 * torn - t * 0.4) * front * 0.95 * fade + heat(0.35 * torn) * bed * 0.7 * fade;
		cover = clamp(front * 0.35 + bed * 0.4, 0.0, 1.0) * fade * smoothstep(1.0, 0.94, away);
		rgb *= smoothstep(1.0, 0.94, away);
	} else {
		float turn = atan(p.y, p.x) + away * 5.0 - TIME * 6.0;
		float swirl = pow(0.5 + 0.5 * sin(turn * 3.0 + cloudy(p * 4.0 + TIME) * 3.0), 3.0);
		rgb = vec3(0.12, 0.62, 1.6) * (exp(-away * 4.6) * 1.2 + swirl * exp(-away * 3.2) * 0.8) * smoothstep(1.0, 0.6, away);
		rgb += (astral > 0.5 ? vec3(0.5, 0.4, 1.9) : vec3(1.8, 0.65, 0.14)) * smoothstep(0.5, 0.95, power) * exp(-away * 6.5);
	}
	ALBEDO = rgb * power;
	ALPHA = cover * clamp(power, 0.0, 1.0);
}
