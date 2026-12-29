shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Petals that fall and lights that rise, without any work on the processor.
// INSTANCE_CUSTOM is random. Its last number tells the two apart.

uniform vec3 box = vec3(44.0, 9.0, 44.0);
varying float faint;
varying float petal;
varying vec3 tone;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	petal = step(0.45, luck.w);
	float clock = rain_beat.x;
	vec2 at = MIDDLE + (luck.xz - 0.5) * box.xz;
	float y;
	float size;
	if (petal > 0.5) {
		y = 5.9 + mod(luck.y * box.y - clock * (0.35 + 0.3 * luck.w), box.y);
		at += vec2(sin(clock * 0.7 + luck.x * 40.0), cos(clock * 0.55 + luck.z * 40.0)) * 0.7 + mod(clock * vec2(0.25, 0.10), box.xz);
		at = MIDDLE + mod(at - MIDDLE + box.xz * 0.5, box.xz) - box.xz * 0.5;
		size = 0.045 + 0.03 * luck.y;
	} else {
		// Half of the lights gather around the circle.
		if (luck.w < 0.24) {
			float turn = luck.x * TAU + clock * 0.12;
			at = MIDDLE + vec2(cos(turn), sin(turn)) * (1.6 + 6.5 * luck.z) * (1.0 - 0.35 * awakening.w);
		}
		float climb = mod(luck.y * 6.5 + clock * (0.25 + 0.35 * luck.z), 6.5);
		y = 5.8 + climb;
		at += vec2(sin(clock * 0.9 + luck.y * 30.0), cos(clock * 1.1 + luck.x * 30.0)) * 0.22;
		size = 0.020 + 0.028 * luck.z;
	}
	vec3 place = vec3(at.x, y, at.y);
	vec3 way = CAMERA_POSITION_WORLD - place;
	float gap = length(way);
	vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
	vec3 up = normalize(cross(way, right));
	float turn = petal * (clock * (1.0 + luck.x * 2.0) + luck.z * 9.0);
	vec2 corner = (UV - 0.5) * 2.0;
	corner.x *= mix(1.0, 0.35 + 0.65 * abs(sin(clock * 1.7 + luck.y * 20.0)), petal);
	corner = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * corner;
	size *= 1.0 + gap * 0.02;
	VERTEX = place + (right * corner.x + up * corner.y) * size;
	float part = petal > 0.5 ? 1.0 : smoothstep(5.8, 6.5, y) * smoothstep(12.2, 9.5, y);
	faint = part * smoothstep(0.6, 1.6, gap) * (1.0 - smoothstep(24.0, 34.0, gap));
	tone = petal > 0.5 ? mix(vec3(0.62, 0.30, 0.66), vec3(0.92, 0.52, 0.78), luck.x) * (0.35 + 0.35 * dot(shade_tint, vec3(0.5)))
		: magic_tint(at, 0.35 + 0.5 * luck.x) * (0.9 + 0.5 * sin(clock * 3.0 + luck.z * 50.0)) * awakening.z * 1.3;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float leaf = 1.0 - smoothstep(0.75, 0.95, length(vec2(p.x * 1.5, p.y + 0.25 * p.x * p.x)));
	float spark = pow(max(0.0, 1.0 - length(p)), 2.4);
	ALBEDO = tone * mix(1.0, 0.75 + 0.35 * p.y, petal);
	ALPHA = mix(spark, leaf * 0.9, petal) * faint;
}
