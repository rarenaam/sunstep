shader_type canvas_item;
// The picture bends towards the middle and comes apart in its colors while the
// runner passes through a rift.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float bend : hint_range(0.0, 1.0) = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 light : source_color = vec3(0.87, 0.96, 1.0);
// Above 0 the picture falls apart into dust that is drawn to the middle.
uniform float dust : hint_range(0.0, 1.0) = 0.0;
uniform vec3 deep : source_color = vec3(0.16, 0.45, 0.95);

float saw(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void fragment() {
	vec2 way = SCREEN_UV - 0.5;
	float shape = SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
	vec2 even = vec2(way.x / shape, way.y);
	float away = length(even);
	float angle = bend * bend * 0.9 * exp(-away * 2.6);
	mat2 spin = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	float squeeze = 1.0 - bend * 0.42 * exp(-away * 1.7);
	float ripple = sin(away * 34.0 - TIME * 16.0) * 0.012 * bend;
	vec2 to = spin * even * (squeeze + ripple);
	to.x *= shape;
	vec2 split = way * 0.030 * bend;
	vec3 rgb = vec3(texture(screen, to + 0.5 + split).r, texture(screen, to + 0.5).g, texture(screen, to + 0.5 - split).b);
	float turn = atan(even.y, even.x) / TAU;
	float rays = saw(turn * 13.0 + 0.3 * sin(away * 5.0 - TIME * 3.0)) * saw(turn * 29.0 - TIME * 0.5);
	float edge = smoothstep(0.25, 0.95, away);
	rgb = mix(rgb, deep, clamp(edge * bend * 0.65, 0.0, 1.0));
	rgb += light * rays * edge * bend * 0.35;
	if (dust > 0.0) {
		vec2 grid = vec2(250.0, 250.0 * shape);
		vec2 drift = vec2(0.0, -0.05 * dust * dust) + way * 0.10 * dust;
		// It blows about, so no straight rows are left of it.
		drift += vec2(sin(even.y * 23.0 + TIME * 1.3 + sin(even.x * 31.0)), cos(even.x * 19.0 - TIME + sin(even.y * 37.0))) * 0.016 * dust;
		vec2 cell = floor((SCREEN_UV + drift) * grid);
		float luck = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float cloud = fract(sin(dot(floor(cell / 9.0), vec2(39.3, 11.1))) * 24634.6);
		float gone = smoothstep(0.0, 0.12, dust * 1.25 - luck * 0.55 - cloud * 0.35 - 0.12 * away);
		vec2 seat = fract((SCREEN_UV + drift) * grid) - 0.5;
		float speck = smoothstep(0.40, 0.05, length(seat)) * step(0.72, luck);
		// What is still there shrinks to a grain before it goes.
		float grain = smoothstep(0.78 - 0.5 * gone, 0.55 - 0.5 * gone, length(seat));
		float loose = smoothstep(0.0, 0.10, dust * 1.45 - luck * 0.55 - cloud * 0.35 - 0.12 * away);
		rgb = mix(rgb, deep * 0.12 + light * speck * max(0.0, 0.3 + 0.7 * sin(luck * 90.0 + TIME * 5.0)) * 0.9, max(gone, loose * (1.0 - grain)));
	}
	vec3 tunnel = mix(light, deep, clamp(away * 0.9 + rays * 0.35 - 0.12, 0.0, 1.0));
	COLOR = vec4(mix(rgb, tunnel, cover), 1.0);
}
