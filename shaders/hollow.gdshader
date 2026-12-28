shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
#include "res://shaders/air.gdshaderinc"
// Everything that comes out of the Null: near-black plates, violet light in the
// seams and a pale rim that keeps the shape readable against dark ground.

uniform float veins = 1.0;
uniform float gloss = 0.0;
// How strongly it glows: it drinks, winds up or is about to leap.
uniform float heat = 0.6;
// White for a moment when it is struck.
uniform float flash = 0.0;
// Loose parts trail behind.
uniform float sway = 0.0;
// Splinters get out of the way when they fly past the camera.
uniform bool scrap = false;
uniform vec3 null_light : source_color = vec3(0.67, 0.30, 1.0);
uniform vec3 null_core : source_color = vec3(0.98, 0.80, 1.0);
varying vec3 body;
varying float light;
varying float eye;
varying vec3 place;

float grain(vec3 p) {
	return fract(sin(dot(p, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
}

float mist(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(mix(grain(i), grain(i + vec3(1, 0, 0)), f.x), mix(grain(i + vec3(0, 1, 0)), grain(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(grain(i + vec3(0, 0, 1)), grain(i + vec3(1, 0, 1)), f.x), mix(grain(i + vec3(0, 1, 1)), grain(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	body = VERTEX;
	light = COLOR.a;
	eye = UV2.x;
	float loose = smoothstep(0.25, 1.1, VERTEX.z) * sway;
	VERTEX.x += sin(TIME * 3.4 + VERTEX.z * 4.0) * 0.12 * loose;
	VERTEX.y += cos(TIME * 2.6 + VERTEX.z * 3.0) * 0.09 * loose;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (scrap) {
		VERTEX *= smoothstep(1.0, 3.0, length((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz));
	}
}

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float facing = clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float seam = abs(mist(body * 4.6 + vec3(0.0, TIME * 0.10, 0.0)) - 0.5);
	float vein = (1.0 - smoothstep(0.010, 0.050, seam)) * veins;
	vec3 glow = null_light * (vein * 0.9 + light * 1.1) * heat;
	glow += null_light * pow(1.0 - facing, 3.0) * 0.42;

	if (eye > 0.5) {
		// The iris burns, the pupil is a slit into nothing.
		float away = length(UV * vec2(1.0, 0.92));
		float iris = 1.0 - smoothstep(0.52, 0.60, away);
		float ring = smoothstep(0.30, 0.58, away) * iris;
		float rays = 0.86 + 0.14 * sin(atan(UV.y, UV.x) * 13.0 + sin(TIME * 1.3) * 0.7);
		float opening = 0.105 + 0.03 * sin(TIME * 2.1);
		float slit = 1.0 - smoothstep(opening * 0.75, opening, abs(UV.x) / max(0.001, 1.0 - UV.y * UV.y / 0.27));
		slit *= step(abs(UV.y), 0.52);
		vec3 burning = mix(null_core, null_light, ring) * rays * (0.65 + heat * 0.75);
		glow = mix(glow, burning, iris);
		glow = mix(glow, vec3(0.01, 0.0, 0.02), slit * iris);
		tint = mix(tint, vec3(0.0), iris);
	}
	// Chitin with fine scratches. Bright seams bleed into the damp air.
	float worn = mist(body * vec3(17.0, 9.0, 17.0));
	ALBEDO = tint * (0.7 + 0.6 * worn);
	EMISSION = mix(glow * (1.0 + 0.6 * glow), vec3(1.6, 1.45, 1.6), flash);
	ROUGHNESS = mix(0.42 + 0.30 * worn, 0.10 + 0.12 * worn, gloss);
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	SPECULAR = 0.5;
}
