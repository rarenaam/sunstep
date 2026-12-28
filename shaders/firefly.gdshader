shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A spark of Essence that drifts over the grass at night.

global uniform float night_glow;

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	float away = length(UV * 2.0 - 1.0);
	float glow = exp(-away * away * 28.0) * 1.5 + exp(-away * 5.0) * 0.28;
	ALBEDO = COLOR.rgb * COLOR.a * glow * smoothstep(1.0, 0.7, away) * night_glow;
}
