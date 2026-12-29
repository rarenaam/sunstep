shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, fog_disabled;
#include "res://shaders/surface.gdshaderinc"
// A runner in the Astral Form: glass made of light. The world shows through,
// the blue of the mark spreads over the body in veins, and the eyes shine.
// The world behind is painted on instead of blended in, so arms never show
// through the chest. CUSTOM0 holds the place of a vertex at rest.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D outfit_color : source_color, filter_linear_mipmap;
// From skin and cloth at 0 to light at 1. It starts at the mark.
uniform float power = 1.0;
// Drops when the form is about to give way.
uniform float steady = 1.0;

const vec3 MARK = vec3(0.0, 1.53, 0.09);
const vec3 DEEP = vec3(0.10, 0.14, 0.62);
const vec3 BLUE = vec3(0.16, 0.62, 1.05);
const vec3 PALE = vec3(0.80, 0.97, 1.10);
const vec3 VIOLET = vec3(0.52, 0.30, 1.05);

varying vec3 rest;
varying flat float stuff;
varying vec3 dye;

void vertex() {
	rest = CUSTOM0.xyz;
	stuff = CUSTOM0.w;
	dye = COLOR.rgb;
	// Hardly noticeable: the outline ripples like something without weight.
	VERTEX += NORMAL * (0.004 + 0.005 * sin(rest.y * 21.0 - TIME * 4.0)) * power;
}

float field(vec3 p) {
	return soft_grain(p.xy + p.z * 0.7) * 0.5 + soft_grain(p.zy * 1.1 + p.x * 0.6 + 3.7) * 0.5;
}

void fragment() {
	float away = distance(rest, MARK);
	float front = power * 2.3 - away;
	float turned = smoothstep(0.0, 0.16, front);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	// What it was a moment ago, in the light of the moment.
	vec3 cloth = texture(outfit_color, UV).rgb * mix(vec3(0.75), sqrt(max(dye, vec3(0.0))), 0.6) * (0.75 - 0.35 * edge);

	vec2 bend = NORMAL.xy * vec2(1.0, -1.0) * 0.022 * (1.0 - edge * 0.6);
	vec3 behind = textureLod(screen, SCREEN_UV + bend, 0.0).rgb;
	float climb = clamp(rest.y / 1.8, 0.0, 1.0);
	vec3 body = mix(DEEP, BLUE, 0.35 + 0.45 * climb);
	// Folds and hands stay readable inside the glass.
	float detail = dot(texture(outfit_color, UV).rgb, vec3(0.3, 0.6, 0.1));
	vec3 rgb = mix(behind * vec3(0.62, 0.78, 1.0), body, 0.40 + 0.18 * detail);
	// Every player keeps a little of their own color.
	rgb += normalize(dye + 0.02) * 0.07;

	// Veins: ridges of a slow field, with light that runs out from the mark.
	vec3 p = rest * 6.5 + vec3(0.0, -TIME * 0.05, 0.0);
	float warp = field(p * 0.7 + 5.0);
	float ridge = 1.0 - abs(2.0 * field(p + warp * 1.6) - 1.0);
	float vein = smoothstep(0.90, 0.985, ridge);
	float halo = smoothstep(0.66, 0.98, ridge);
	float run = fract(away * 1.15 - TIME * 0.75);
	float beat = 0.35 + 0.65 * exp(-run * 5.0);
	rgb += (BLUE * halo * 0.22 + PALE * vein * 0.75) * beat;

	rgb += mix(BLUE, VIOLET, 0.35 + 0.35 * sin(rest.y * 5.0 - TIME * 1.7)) * pow(edge, 1.7) * 0.95;
	rgb += PALE * pow(edge, 5.0) * 0.55;
	if (rest.y > 1.5) {
		// The eyes give light.
		vec2 eye = vec2(abs(rest.x) - 0.036, rest.y - 1.684);
		float seen = step(rest.z, -0.06);
		rgb += PALE * (exp(-dot(eye * vec2(1.0, 1.5), eye * vec2(1.0, 1.5)) * 14000.0) * 1.7 + exp(-dot(eye, eye) * 2600.0) * 0.40) * seen;
	}
	rgb *= 0.55 + 0.45 * steady;
	rgb = mix(mix(behind, rgb, 0.45), rgb, steady);
	float rim = exp(-pow(front * 9.0 - 0.4, 2.0)) * (1.0 - smoothstep(0.92, 1.0, power));
	ALBEDO = mix(cloth, rgb, turned) + PALE * rim * 1.1;
}
