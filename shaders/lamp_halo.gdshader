shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// The glow around a lamp in damp air, with faint beams falling out of it.

instance uniform vec4 tone : source_color = vec4(1.0, 0.64, 0.29, 1.0);
varying float faint;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 way = CAMERA_POSITION_WORLD - center;
	float away = length(way);
	way /= max(away, 0.001);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
	vec3 up = cross(way, right);
	vec3 at = center + (right * VERTEX.x + up * VERTEX.y) * size + way * min(0.35, away * 0.3);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	faint = smoothstep(0.8, 3.0, away) * (1.0 - smoothstep(60.0, 95.0, away));
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float away = length(p);
	float glow = exp(-away * away * 26.0) * 0.55 + exp(-away * 5.2) * 0.30;
	// Beams under the hood of the lantern.
	float angle = atan(p.x, p.y);
	float beams = 0.55 + 0.45 * sin(angle * 13.0 + 1.3) * sin(angle * 5.0 - TIME * 0.13);
	float cone = smoothstep(0.62, 0.18, abs(p.x) / max(p.y + 0.06, 0.02)) * smoothstep(0.0, 0.10, p.y);
	glow += cone * beams * exp(-away * 2.6) * 0.20;
	float flicker = 0.95 + 0.05 * sin(TIME * 7.3 + MODEL_MATRIX[3].x) * sin(TIME * 3.1 + MODEL_MATRIX[3].z);
	ALBEDO = tone.rgb * max(glow - 0.004, 0.0) * smoothstep(1.0, 0.72, away) * faint * flicker * mix(0.15, 1.0, lamp_glow) * 1.25;
}
