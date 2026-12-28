shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;

uniform vec3 lit : source_color = vec3(1.0, 0.985, 0.955);
uniform vec3 middle : source_color = vec3(0.86, 0.92, 0.98);
uniform vec3 shade : source_color = vec3(0.69, 0.80, 0.94);
uniform vec3 horizon : source_color = vec3(0.80, 0.905, 0.955);
uniform vec3 sun = vec3(0.42, 0.74, 0.52);
uniform float sink_level = -45.0;
varying vec3 facing;
varying vec3 place;

void vertex() {
	facing = normalize(mat3(MODEL_MATRIX) * (NORMAL / vec3(1.0, 0.45, 1.0)));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float light = dot(normalize(facing), normalize(sun));
	vec3 tint = mix(shade, middle, smoothstep(-0.45, 0.10, light));
	tint = mix(tint, lit, smoothstep(0.22, 0.62, light));
	// Melt into the cloud sea at the foot and into the haze far away.
	tint = mix(middle, tint, smoothstep(-1.0, 7.0, place.y - sink_level));
	ALBEDO = mix(tint, horizon, smoothstep(90.0, 620.0, length(VERTEX)) * 0.85);
}
