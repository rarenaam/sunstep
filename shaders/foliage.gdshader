shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform float amplitude = 0.18;
uniform float wind_rate = 1.7;
varying vec3 tint;

void vertex() {
	tint = COLOR.rgb;
	float world_phase = dot(MODEL_MATRIX[3].xz, vec2(0.39, 0.27));
	float sway = sin(TIME * wind_rate + world_phase + VERTEX.y * 0.57);
	float flutter = sin(TIME * 2.3 + world_phase * 1.29 + VERTEX.z * 0.8);
	VERTEX.x += sway * COLOR.a * amplitude;
	VERTEX.z += flutter * COLOR.a * amplitude * 0.53;
}
void fragment() {
	if (length(VERTEX) < 0.36) {
		discard;
	}
	ALBEDO = tint;
	ROUGHNESS = 0.98;
}
