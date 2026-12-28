shader_type canvas_item;
// The picture bends towards the middle and comes apart in its colors while the
// runner passes through a rift.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float bend : hint_range(0.0, 1.0) = 0.0;
uniform float cover : hint_range(0.0, 1.0) = 0.0;
uniform vec3 light : source_color = vec3(0.87, 0.96, 1.0);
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
	vec3 tunnel = mix(light, deep, clamp(away * 0.9 + rays * 0.35 - 0.12, 0.0, 1.0));
	COLOR = vec4(mix(rgb, tunnel, cover), 1.0);
}
