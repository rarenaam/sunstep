shader_type spatial;
render_mode unshaded, shadows_disabled;
// A wet window at night: lights of a street far below, and drops on the glass.
// The game moves the clock, so everything can stop in the middle of falling.

uniform float clock = 0.0;
uniform vec2 pane = vec2(1.93, 1.32);

float dice(vec2 at) {
	return fract(sin(dot(at, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	vec3 color = mix(vec3(0.022, 0.030, 0.070), vec3(0.010, 0.013, 0.036), uv.y);
	// Roofs across the street, with a few windows that are still lit.
	float house = floor(uv.x * 5.0);
	float roof = 0.24 + 0.20 * dice(vec2(house, 3.0));
	vec2 bend = vec2(0.0);
	// Drops that run down, each in its own lane.
	float wet = 0.0;
	for (int layer = 0; layer < 2; layer++) {
		float lanes = layer == 0 ? 13.0 : 23.0;
		float lane = floor(uv.x * lanes);
		float speed = 0.10 + 0.22 * dice(vec2(lane, float(layer) + 7.0));
		float fall = uv.y * 1.9 + clock * speed + dice(vec2(lane, float(layer))) * 4.0;
		float turn = floor(fall);
		vec2 in_lane = vec2(fract(uv.x * lanes) - 0.5 - 0.22 * sin(uv.y * 11.0 + lane), fract(fall));
		float seen = step(0.42, dice(vec2(lane, turn + float(layer) * 31.0)));
		float drop = seen * smoothstep(0.30, 0.0, length(in_lane * vec2(1.0, 6.0) - vec2(0.0, 1.2)));
		float tail = seen * smoothstep(0.16, 0.0, abs(in_lane.x)) * smoothstep(0.20, 0.32, in_lane.y) * smoothstep(1.0, 0.4, in_lane.y) * 0.34;
		wet += drop + tail;
		bend += vec2(in_lane.x, in_lane.y - 0.2) * drop;
	}
	vec2 seen_at = uv + bend * 0.35;
	house = floor(seen_at.x * 5.0);
	roof = 0.24 + 0.20 * dice(vec2(house, 3.0));
	if (seen_at.y < roof) {
		color = vec3(0.007, 0.009, 0.020);
		vec2 cell = floor(seen_at * vec2(20.0, 15.0));
		vec2 inner = abs(fract(seen_at * vec2(20.0, 15.0)) - 0.5);
		float lit = step(0.80, dice(cell)) * smoothstep(0.42, 0.24, inner.x) * smoothstep(0.42, 0.24, inner.y);
		color += lit * mix(vec3(0.85, 0.52, 0.20), vec3(0.35, 0.45, 0.75), step(0.93, dice(cell + 4.0)));
	}
	// A street lamp below, soft behind the wet glass.
	color += vec3(0.75, 0.43, 0.16) * exp(-22.0 * length((seen_at - vec2(0.72, 0.10)) * vec2(1.0, 0.8))) * 1.5;
	color += vec3(0.30, 0.17, 0.07) * exp(-5.0 * length((seen_at - vec2(0.72, 0.10)) * vec2(1.0, 0.8))) * 0.5;
	color += vec3(0.10, 0.14, 0.24) * wet;
	ALBEDO = color * 1.35;
	FOG = vec4(0.0);
}
