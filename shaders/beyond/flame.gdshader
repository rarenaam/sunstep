shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled, world_vertex_coords;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// Fire on a sheet that turns to the eye: candles in amber, bowls in violet.
// COLOR.r is 1 for violet fire. The size comes from the instance.

varying float strange;
varying float luck;
varying vec3 seat;

void vertex() {
	seat = MODEL_MATRIX[3].xyz;
	luck = chance(seat.xz) * 20.0;
	strange = COLOR.r;
	vec3 way = CAMERA_POSITION_WORLD - seat;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), way) + vec3(0.0001));
	float size = length(MODEL_MATRIX[0].xyz);
	float up = 1.0 - UV.y;
	float lean = (sin(TIME * 2.1 + luck) + sin(TIME * 5.3 + luck * 2.0) * 0.5) * 0.07 * up * up;
	VERTEX = seat + side * ((UV.x - 0.5) + lean) * size + vec3(0.0, up * size * 1.7, 0.0);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	float lick = soft_grain(vec2(p.x * 2.2 + luck, p.y * 2.6 - TIME * 2.6)) * 0.6 + soft_grain(vec2(p.x * 5.0 - luck, p.y * 5.0 - TIME * 4.4)) * 0.4;
	float wild = mix(0.10, 0.62, strange);
	float wide = mix(0.30, 0.62, strange) * sqrt(max(p.y, 0.0) + 0.05) * (1.0 - p.y) * 2.1;
	float body = 1.0 - smoothstep(0.0, 1.0, abs(p.x + (lick - 0.5) * wild * p.y) / max(wide, 0.02));
	body *= smoothstep(1.0, 0.45, p.y + (lick - 0.4) * wild) * smoothstep(0.0, 0.05, p.y);
	float heart = smoothstep(0.35, 0.95, body);
	vec3 amber = mix(vec3(1.0, 0.36, 0.06), vec3(1.0, 0.86, 0.50), heart);
	vec3 violet = mix(magic_tint(seat.xz, 0.0) * 0.9, magic_tint(seat.xz, 1.0), heart);
	ALBEDO = mix(amber, violet, strange) * mix(0.75 + 1.1 * heart, 0.55 + 0.55 * heart, strange);
	ALPHA = clamp(body * 1.5, 0.0, 1.0) * mix(0.95, 0.80, strange);
}
