shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 cloth : source_color = vec4(0.91, 0.43, 0.24, 1.0);

void vertex() {
	float space = MODEL_MATRIX[3].x * 0.53 + MODEL_MATRIX[3].z * 0.34;
	VERTEX.z += sin(TIME * 2.8 + UV.x * 5.0 + space) * UV.y * 0.14;
}
void fragment() {
	ALBEDO = cloth.rgb;
	ROUGHNESS = 0.89;
}
