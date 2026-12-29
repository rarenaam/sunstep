shader_type spatial;
render_mode world_vertex_coords, cull_disabled;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Blades of grass and small flowers. All patches share a few meshes. The shader
// puts every blade on the ground with a map of the island. VERTEX.xz is the
// root, UV.x runs across a blade and UV.y from root to tip, NORMAL is the side
// it leans to. COLOR holds random numbers, UV2.x is 1 for a petal.

uniform sampler2D lay_of_land : filter_linear, repeat_disable;
uniform sampler2D turf : source_color, filter_linear, repeat_disable;
uniform sampler2D kept_clear : filter_linear, repeat_disable;
uniform vec2 corner;
uniform float spacing = 1.0;
uniform float columns = 100.0;
uniform float blade_height = 0.40;
uniform float blade_width = 0.026;
/// Blades shrink away towards this distance.
uniform float reach = 18.0;
// What the light between the blades does to their green.
uniform float dew = 1.0;
uniform vec3 cast = vec3(0.80, 0.90, 0.60);
varying vec3 tint;
varying vec3 place;
varying float shine;
varying float ember;

void vertex() {
	vec3 root = VERTEX;
	vec2 at = (root.xz - corner) / spacing;
	vec2 uv = (at + 0.5) / columns;
	// Height, then meters to the path, to the water and to the cliff.
	vec4 lay = textureLod(lay_of_land, uv, 0.0);
	float clear = textureLod(kept_clear, at / (columns - 1.0), 0.0).r;
	float broad = soft_grain(root.xz * 0.33);
	float middle = soft_grain(root.xz * 1.3 + 7.0);
	float away = distance(CAMERA_POSITION_WORLD, vec3(root.x, lay.r, root.z));
	float grow = smoothstep(-0.02, 1.15, lay.g + (middle - 0.5) * 0.7) * 0.85 + 0.15 * smoothstep(0.0, 0.15, lay.g + (middle - 0.5) * 0.3);
	grow *= smoothstep(0.15, 0.9, lay.b) * smoothstep(0.05, 0.7, lay.a) * smoothstep(0.35, 0.95, clear);
	grow *= 1.0 - smoothstep(reach * 0.66, reach, away + COLOR.r * 3.0);
	float size = blade_height * grow * mix(0.55, 1.18, broad * 0.6 + middle * 0.4) * mix(0.68, 1.22, COLOR.r);
	float up = UV.y;
	vec3 lean = NORMAL;
	vec3 side = vec3(-lean.z, 0.0, lean.x);

	float gust = sin(TIME * 1.15 + root.x * 0.21 + root.z * 0.16) * 0.5 + sin(TIME * 2.7 + root.x * 0.9 - root.z * 0.6 + COLOR.g * 2.0) * 0.22;
	vec2 bend = lean.xz * (0.16 + 0.34 * COLOR.b) + vec2(0.24, 0.13) * (0.45 + gust);
	vec2 from = root.xz - walker.xz;
	float near = length(from);
	float pressed = smoothstep(0.80, 0.18, near) * smoothstep(1.1, 0.4, abs(walker.y - lay.r));
	bend += from / max(near, 0.05) * pressed * 1.3;
	size *= 1.0 - pressed * 0.45;

	float flower = UV2.x;
	if (flower > 0.0) {
		// Flowers stand together in some places and are missing in others.
		size *= smoothstep(0.56, 0.72, soft_grain(root.xz * 0.27 + 31.0)) * 1.15;
	}
	float wide = blade_width * (1.0 + away * 0.055) * smoothstep(0.02, 0.10, size);
	vec3 tip = vec3(bend.x, 0.0, bend.y) * size * up * up;
	VERTEX = vec3(root.x, lay.r - 0.02, root.z) + tip + vec3(0.0, size * up * (1.0 - dot(bend, bend) * 0.16 * up), 0.0);
	if (flower > 0.5) {
		VERTEX += (side * UV.x + lean * COLOR.a + vec3(0.0, 0.25 * COLOR.a, 0.0)) * smoothstep(0.03, 0.12, size) * (1.0 + away * 0.03);
	} else {
		VERTEX += side * UV.x * wide * (1.0 - up * 0.86);
	}
	place = VERTEX;
	NORMAL = normalize(vec3(lean.x * 0.30 + side.x * UV.x * 0.25, 1.0, lean.z * 0.30 + side.z * UV.x * 0.25));

	vec3 green = textureLod(turf, uv, 0.0).rgb;
	green *= mix(0.72, 1.18, COLOR.g) * cast;
	green = mix(green, green * vec3(1.45, 1.08, 0.66), smoothstep(0.66, 0.95, COLOR.b * 0.6 + broad * 0.4) * up);
	// Reeds and wet roots by the water.
	green = mix(green, green * vec3(0.72, 0.98, 0.80), smoothstep(3.0, 0.6, lay.b));
	tint = green * mix(0.46, 1.10, up * (0.4 + 0.6 * up));
	tint *= air_footing(vec3(root.x, lay.r, root.z));
	shine = up;
	ember = 0.0;
	if (flower > 0.5) {
		float kind = fract(COLOR.g * 5.0 + soft_grain(root.xz * 0.11) * 3.0);
		vec3 petal = kind < 0.55 ? vec3(0.80, 0.78, 0.74) : (kind < 0.8 ? vec3(0.42, 0.38, 0.72) : vec3(0.84, 0.60, 0.16));
		tint = mix(vec3(0.62, 0.36, 0.05), petal, smoothstep(0.0, 0.016, length(vec2(UV.x, COLOR.a))));
		ember = 1.0;
	}
	if (living < 9000.0) {
		tint = mix(tint, essence_ash(tint), essence_lost(root.xz, 0.0)) + ESSENCE_LIGHT * essence_front(root.xz, 0.0) * 0.15 * up;
	}
}

void fragment() {
	ALBEDO = tint;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	BACKLIGHT = tint * vec3(1.1, 1.0, 0.45) * shine;
	EMISSION = tint * vec3(0.98, 1.00, 0.76) * dot(shade_tint, vec3(0.50))
		+ (tint + vec3(0.02, 0.10, 0.16)) * ember * night_glow * 1.1;
	ROUGHNESS = 0.9;
	SPECULAR = 0.1;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}

void light() {
	float power = LIGHT_IS_DIRECTIONAL ? ATTENUATION : min(ATTENUATION, 0.9);
	float front = max(0.0, (dot(NORMAL, LIGHT) + 0.8) / 3.24);
	DIFFUSE_LIGHT += LIGHT_COLOR * power / PI * (front + (1.0 - front) * BACKLIGHT);
	// Dew on the tips.
	float gleam = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), 18.0);
	SPECULAR_LIGHT += LIGHT_COLOR * power / PI * gleam * shine * dampness * dew * 0.10;
}
