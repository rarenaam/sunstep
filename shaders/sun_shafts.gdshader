shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
// Shafts of light between trees and islands. From every point it looks towards
// the sun, and counts how much open sky lies on the way. It covers the whole
// picture, but folds away as soon as the sun is behind the eye.

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform int steps = 22;
uniform float strength : hint_range(0.0, 2.0) = 1.0;
varying flat vec2 sun_at;
varying flat float power;

void vertex() {
	vec3 toward = (VIEW_MATRIX * vec4(sun_way, 0.0)).xyz;
	vec4 seen = PROJECTION_MATRIX * vec4(toward, 0.0);
	sun_at = seen.xy / max(seen.w, 0.01) * 0.5 + 0.5;
	// Strongest while the sun is low and in the picture.
	power = strength * smoothstep(0.30, 0.80, -toward.z) * mix(1.0, 0.30, smoothstep(0.35, 0.85, sun_way.y));
	vec2 outside = max(abs(sun_at - 0.5) - 0.5, vec2(0.0));
	power *= smoothstep(0.55, 0.0, length(outside));
	POSITION = vec4(power > 0.01 ? VERTEX.xy * 2.0 : vec2(2.0), 1.0, 1.0);
}

void fragment() {
	vec2 shape = vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
	vec2 way = sun_at - SCREEN_UV;
	way *= min(1.0, 0.62 / max(length(way * shape), 0.001));
	// Four neighbors look at different places and share what they see.
	vec2 seat = mod(floor(FRAGCOORD.xy), 2.0);
	float offset = seat.x * 0.5 + abs(seat.x - seat.y) * 0.25 + 0.125;
	// The sky is bright enough by itself.
	float here = textureLod(depth_map, SCREEN_UV, 0.0).r <= 0.0 ? 0.55 : 1.0;
	float open = 0.0;
	float total = 0.0;
	for (int i = 0; i < steps; i++) {
		float t = (float(i) + offset) / float(steps);
		vec2 at = SCREEN_UV + way * t;
		float weight = 0.15 + t * t;
		// Outside the picture there is only sky. It takes over softly at the edge.
		vec2 border = smoothstep(vec2(0.0), vec2(0.07), min(at, 1.0 - at));
		float sky = textureLod(depth_map, clamp(at, vec2(0.001), vec2(0.999)), 0.0).r <= 0.0 ? 1.0 : 0.0;
		open += weight * mix(1.0, sky, border.x * border.y);
		total += weight;
	}
	open /= total;
	open += (0.5 - seat.x) * dFdx(open);
	open += (0.5 - seat.y) * dFdy(open) * (OUTPUT_IS_SRGB ? 1.0 : -1.0);
	// Without anything in the way there are no shafts, only air.
	float shafts = pow(open, 1.7) * mix(0.14, 1.0, smoothstep(0.02, 0.30, 1.0 - open));
	float near = length((sun_at - SCREEN_UV) * shape);
	shafts *= smoothstep(1.05, 0.0, near);
	ALBEDO = (glow_tint * 0.48 + sun_tint * 0.26) * shafts * power * here;
}
