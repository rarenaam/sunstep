shader_type sky;

uniform vec3 zenith : source_color = vec3(0.15, 0.49, 0.80);
uniform vec3 horizon : source_color = vec3(0.80, 0.905, 0.955);
uniform vec3 cloud_tint : source_color = vec3(1.0, 0.99, 0.965);

float seed(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(seed(i), seed(i + vec2(1,0)), f.x),
		mix(seed(i + vec2(0,1)), seed(i + vec2(1)), f.x), f.y);
}
void sky() {
	float elevation = max(0.0, EYEDIR.y);
	vec3 rgb = mix(horizon, zenith, smoothstep(0.0, 0.42, elevation));
	vec2 plane = EYEDIR.xz / (0.25 + elevation) * vec2(2.6, 3.9) + vec2(2.7, 5.0);
	float shape = noise2(plane) * 0.66 + noise2(plane * 2.13) * 0.23
		+ noise2(plane * 4.04) * 0.11;
	float clouds = smoothstep(0.59, 0.718, shape) * smoothstep(0.010, 0.16, elevation);
	float lighting = smoothstep(0.50, 0.68, shape + noise2(plane + vec2(0.12, -0.3)) * 0.11);
	vec3 cloud = mix(vec3(0.78, 0.88, 0.94), cloud_tint, lighting);
	rgb = mix(rgb, cloud, clouds * 0.78);
	if (LIGHT0_ENABLED) {
		float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		rgb += vec3(0.24, 0.14, 0.04) * pow(sun, 10.0);
		rgb = mix(rgb, vec3(1.0, 0.94, 0.76), smoothstep(0.9990, 0.99955, sun));
	}
	COLOR = rgb;
}
