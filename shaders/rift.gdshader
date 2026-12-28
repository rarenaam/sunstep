shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;
// The crack in time. Drawn on one quad that turns towards the camera.

uniform float power = 1.0;
// Below 1 the crack narrows and fades, for a rift that cannot hold.
uniform float presence : hint_range(0.0, 1.0) = 1.0;
uniform vec3 heart : source_color = vec3(0.90, 0.99, 1.0);
uniform vec3 glow : source_color = vec3(0.16, 0.62, 1.0);
uniform vec3 depths : source_color = vec3(0.06, 0.13, 0.42);

float saw(float x) {
	return abs(fract(x) - 0.5) * 2.0;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 toward = INV_VIEW_MATRIX[3].xyz - origin;
	toward.y = 0.0;
	toward = normalize(toward + vec3(0.0001, 0.0, 0.0));
	vec3 side = cross(vec3(0.0, 1.0, 0.0), toward);
	vec3 place = origin + side * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(place, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float flicker = floor(TIME * 7.0);
	float bend = (saw(p.y * 1.7 + 0.2) - 0.5) * 0.34 + (saw(p.y * 4.3 + 0.6) - 0.5) * 0.16
		+ (saw(p.y * 9.0 + flicker * 0.37) - 0.5) * 0.05;
	float reach = max(0.0, 1.0 - abs(p.y) * 1.08);
	float width = (0.11 + 0.13 * reach + 0.02 * sin(TIME * 2.3)) * reach * (0.75 + power * 0.25) * presence;
	float gap = abs(p.x - bend * reach);
	float inside = 1.0 - smoothstep(width * 0.72, width * 0.78, gap);
	float rim = (1.0 - smoothstep(width, width + 0.035, gap)) * step(0.02, reach);
	float halo = exp(-max(0.0, gap - width) * 7.0) * smoothstep(0.0, 0.35, reach);
	float stars = step(0.93, fract(sin(dot(floor(p * vec2(26.0, 52.0) + vec2(0.0, TIME * 3.0)), vec2(12.98, 78.23))) * 43758.5));
	vec3 tint = mix(glow, heart, rim);
	tint = mix(tint, depths + glow * (0.35 + 0.25 * sin(p.y * 9.0 - TIME * 3.0)) + stars * 0.7, inside);
	ALBEDO = tint * (1.0 + 0.7 * rim);
	ALPHA = clamp(max(rim, halo * 0.55 * power), 0.0, 1.0) * smoothstep(0.0, 0.12, 1.0 - abs(p.x)) * smoothstep(0.0, 0.4, presence);
}
