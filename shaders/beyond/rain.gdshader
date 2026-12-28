shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// All drops at once. Every instance has a random place in a box that follows
// the eye. Close to the circle some of them rise. When the clock stands still
// the streaks draw together into beads that hang in the air.

uniform vec3 box = vec3(26.0, 15.0, 26.0);
varying float faint;
varying float bead;

void vertex() {
	vec4 luck = INSTANCE_CUSTOM;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 at = (luck.xz - 0.5) * box.xz;
	// The box repeats over the world, so drops do not move along with the eye.
	vec2 shift = eye.xz + normalize((INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xz + 0.0001) * box.x * 0.34;
	at += box.xz * round((shift - at) / box.xz);
	float away = length(at - MIDDLE);
	float rises = step(away, 8.5) * step(luck.w, 0.34);
	float speed = mix(9.5 + luck.w * 4.0, -0.75 - luck.y * 0.7, rises);
	float y = luck.y * box.y - rain_beat.x * speed;
	float low = eye.y - box.y * 0.42;
	y = low + mod(y - low, box.y);
	bead = 1.0 - rain_beat.y;
	float long = mix(mix(0.42, 0.07, rises), 0.035, bead);
	float wide = mix(mix(0.0062, 0.014, rises), 0.020, bead);
	vec3 place = vec3(at.x + y * 0.035 * (1.0 - rises), y, at.y);
	vec3 way = eye - place;
	float gap = length(way);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
	wide *= 1.0 + gap * 0.07;
	VERTEX = place + side * (UV.x - 0.5) * 2.0 * wide + vec3(0.035 * (1.0 - bead), 1.0, 0.0) * (0.5 - UV.y) * 2.0 * long;
	float ground = 5.6;
	faint = smoothstep(0.7, 2.2, gap) * (1.0 - smoothstep(box.x * 0.30, box.x * 0.5, gap)) * step(ground, y) * step(luck.x * 0.999, rain_beat.z);
	faint *= mix(0.34, 0.75, max(rises, bead));
	if (faint < 0.004) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float streak = (1.0 - p.x * p.x) * smoothstep(1.0, 0.2, abs(p.y));
	float drop = 1.0 - smoothstep(0.55, 1.0, length(p));
	vec3 rgb = mix(haze_tint * 1.3 + shade_tint * 0.6, vec3(0.75, 0.72, 1.0), 0.45);
	ALBEDO = mix(rgb, vec3(0.55, 0.85, 1.0) + 0.5 * step(length(p - vec2(-0.25, -0.35)), 0.3), bead) + rain_beat.w * 0.6;
	ALPHA = mix(streak, drop, bead) * faint;
}
