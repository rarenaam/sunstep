shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/clouds.gdshaderinc"
// The sea of clouds below the islands: heaps that stand up from the deck, with
// valleys between them. Two sheets of heaps drift through each other, and the
// higher one shows. See tools/build_clouds.py for the picture.

uniform sampler2D cloud_deck : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 center;
uniform float radius = 860.0;
// How high the heaps stand, in meters.
uniform float tall = 27.0;
// How often a place looks towards the sun for a heap in the way.
uniform int steps = 5;

const mat2 TURN = mat2(vec2(0.819, 0.574), vec2(-0.574, 0.819));
varying vec2 plan;
varying float stand;

vec2 first_at(vec2 p) {
	return p / 262.0 + vec2(TIME * 0.00042, 0.0);
}

vec2 other_at(vec2 p) {
	return TURN * p / 171.0 + vec2(0.37, 0.11 - TIME * 0.00050);
}

float heap_at(vec2 p, float level) {
	float a = textureLod(cloud_deck, first_at(p), level).a;
	float b = textureLod(cloud_deck, other_at(p), level + 0.6).a * 0.80;
	// Close to the higher of the two, without a crease where they meet.
	float gap = max(0.10 - abs(a - b), 0.0) / 0.10;
	return max(a, b) + gap * gap * 0.025;
}

void vertex() {
	plan = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	stand = heap_at(plan, 2.0);
	// Flat where it runs into the horizon.
	VERTEX.y += (stand - 0.52) * tall * smoothstep(860.0, 420.0, distance(plan, center));
}

void fragment() {
	vec4 a = texture(cloud_deck, first_at(plan));
	vec4 b = texture(cloud_deck, other_at(plan));
	vec2 lean_b = (b.rg * 2.0 - 1.0) * TURN;
	float share = smoothstep(-0.05, 0.05, b.a * 0.80 - a.a);
	float h = mix(a.a, b.a * 0.80, share);
	vec2 lean = mix(a.rg * 2.0 - 1.0, lean_b, share);
	float open_ = mix(a.b, b.b * 0.92, share);
	// Where two sheets meet lies a valley.
	open_ *= mix(0.62, 1.0, smoothstep(0.0, 0.07, abs(b.a * 0.80 - a.a)));

	vec2 way = plan - CAMERA_POSITION_WORLD.xz;
	float away = length(vec3(way.x, 45.0, way.y));
	float near = smoothstep(210.0, 50.0, away);
	if (near > 0.0) {
		// Smaller billows on top of the large ones.
		vec4 c = texture(cloud_deck, plan / 61.0 + vec2(TIME * 0.0009, 0.0));
		lean += (c.rg * 2.0 - 1.0) * 0.55 * near;
		open_ *= mix(1.0, 0.64 + 0.52 * c.b, near);
	}
	vec3 outward = normalize(vec3(lean.x * 1.25, sqrt(max(1.0 - dot(lean, lean), 0.05)), lean.y * 1.25));

	// The shade of one heap on the next. A low sun makes it long.
	float clear = 1.0;
	float climb = max(sun_way.y, 0.10) / max(length(sun_way.xz), 0.05);
	vec2 sunward = normalize(sun_way.xz + vec2(0.0001, 0.0));
	for (int i = 1; i <= steps; i++) {
		float reach = float(i * i) * 2.2 + 2.0;
		float above = (heap_at(plan + sunward * reach, 2.0) - h) * tall - reach * climb;
		clear = min(clear, 1.0 - clamp((above + 1.0) / (3.0 + reach * 0.22), 0.0, 1.0));
	}
	float side = air_side(way);
	vec3 rgb = cloud_light(dot(outward, sun_way), clamp(open_ * mix(0.75, 1.15, h), 0.0, 1.0), clear, side);
	// Thin edges before the sun let its light through.
	rgb += glow_tint * pow(side, 5.0) * (1.0 - outward.y) * clear * 0.35;

	// It runs into the horizon, wherever the eye is.
	float veil = 1.0 - exp(-max(away - 40.0, 0.0) * 0.0036);
	float edge_of_world = distance(plan, center) / radius;
	ALBEDO = mix(rgb, air_horizon(way), max(veil * 0.94, smoothstep(0.55, 0.88, edge_of_world)));
}
