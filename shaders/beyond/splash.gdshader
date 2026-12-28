shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, world_vertex_coords;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Small crowns where drops land. Each instance keeps its spot and splashes in
// its own rhythm.

varying float age;
varying float faint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float luck = chance(root.xz);
	age = fract(rain_beat.x * (1.3 + luck) + luck * 7.0);
	float gap = distance(root, CAMERA_POSITION_WORLD);
	faint = (1.0 - smoothstep(9.0, 17.0, gap)) * step(age, 0.42) * step(luck, rain_beat.z);
	float part = age / 0.42;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - root) + vec3(0.0001));
	float size = mix(0.03, 0.10, part);
	VERTEX = root + side * (UV.x - 0.5) * 2.0 * size + vec3(0.0, (1.0 - UV.y) * size * 1.5 * (1.0 - part * 0.5), 0.0);
	if (faint < 0.01) {
		VERTEX = vec3(0.0, -9000.0, 0.0);
	}
}

void fragment() {
	float part = age / 0.42;
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float crown = 0.0;
	for (int i = 0; i < 5; i++) {
		float side = (float(i) - 2.0) * 0.42;
		vec2 seat = vec2(side * (0.5 + part * 0.5), part * 2.6 * (1.0 - part) * (1.0 - side * side * 0.35) + 0.08);
		crown += smoothstep(0.11, 0.03, length(p - seat));
	}
	ALBEDO = haze_tint * 1.2 + shade_tint + 0.25;
	ALPHA = clamp(crown, 0.0, 1.0) * faint * (1.0 - part) * 0.6;
}
