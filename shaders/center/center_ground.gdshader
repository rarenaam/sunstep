shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// The battlefield at The Center: old paving in rings, broken by cracks that all
// run to the crystal. The light in them beats along with it. Attributes as in
// ground.gdshader.

uniform sampler2DArray land_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray land_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 middle = vec2(2000.0, -200.0);
// How restless the crystal is, from 0 to 1.
uniform float unrest = 0.3;
uniform vec3 spark : source_color = vec3(1.0, 0.72, 0.36);
uniform vec3 pale : source_color = vec3(1.0, 0.93, 0.78);

const float FLAGSTONE = 0.0;
const float SOIL = 1.0;
const float ROCK = 3.0;

varying vec3 tint;
varying vec3 place;
varying vec3 out_way;

void vertex() {
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = NORMAL;
}

Layer from_above(float index, float size) {
	vec2 uv = place.xz / size;
	return read_layer(land_color, land_relief, uv, index, dFdx(uv), dFdy(uv));
}

void fragment() {
	vec3 outward = normalize(out_way);
	vec2 at = place.xz;
	vec2 p = at - middle;
	float away = length(p);
	float broad = soft_grain(at * 0.17 + 5.0);
	float medium = soft_grain(at * 0.71);
	float small = soft_grain(at * 2.9);
	bool bare = COLOR.a < 0.5;
	float steep = bare ? 1.0 : 1.0 - smoothstep(0.55, 0.78, outward.y + (small - 0.5) * 0.14);
	Layer land = Layer(vec3(0.0), 0.0, vec2(0.0), 1.0);
	if (steep < 0.999) {
		Layer slab = from_above(FLAGSTONE, 3.4);
		slab.color *= vec3(0.80, 0.78, 0.86) * (0.70 + 0.55 * medium);
		// Rings that somebody once laid around it.
		float ring = abs(fract(away / 5.6 + 0.12) - 0.5) * 5.6;
		slab.color *= 1.0 - 0.45 * (1.0 - smoothstep(0.05, 0.16, ring)) * smoothstep(6.0, 7.5, away);
		Layer dust = from_above(SOIL, 2.4);
		dust.color = mix(dust.color, vec3(dot(dust.color, vec3(0.33))), 0.65) * (vec3(0.42, 0.40, 0.50) + tint * 1.3);
		float worn = smoothstep(0.50, 0.78, broad * 0.6 + small * 0.4 + smoothstep(12.0, 30.0, away) * 0.20);
		land = cover_layer(slab, dust, worn, 0.18);
	}
	vec3 normal = normalize(vec3(outward.x + land.slope.x, max(outward.y, 0.05), outward.z - land.slope.y));
	if (steep > 0.001) {
		vec3 share = pow(abs(outward), vec3(5.0));
		share /= share.x + share.y + share.z;
		vec2 uvx = place.zy * vec2(1.0, -1.0) / 5.4 + 0.37;
		vec2 uvz = place.xy * vec2(1.0, -1.0) / 5.4;
		vec2 uvy = place.xz / 5.4;
		Layer x = read_layer(land_color, land_relief, uvx, ROCK, dFdx(uvx), dFdy(uvx));
		Layer z = read_layer(land_color, land_relief, uvz, ROCK, dFdx(uvz), dFdy(uvz));
		Layer y = read_layer(land_color, land_relief, uvy, ROCK, dFdx(uvy), dFdy(uvy));
		vec3 paint = x.color * share.x + z.color * share.z + y.color * share.y;
		float high = x.height * share.x + z.height * share.z + y.height * share.y;
		vec3 bent = vec3(z.slope.x * share.z + y.slope.x * share.y, x.slope.y * share.x + z.slope.y * share.z, x.slope.x * share.x - y.slope.y * share.y);
		float band = soft_grain(vec2(place.y * 0.7 + sin(place.x * 0.23 + place.z * 0.27), 3.0));
		land.color = mix(land.color, paint * vec3(0.62, 0.56, 0.68) * mix(0.6, 1.05, band), steep);
		land.height = mix(land.height, high, steep);
		land.rough = mix(land.rough, 0.85, steep);
		normal = normalize(mix(normal, normalize(outward + bent * 1.35), steep));
	}

	// The cracks: eleven rays that wander, each its own length.
	float turn = atan(p.y, p.x);
	float wander = (soft_grain(vec2(away * 0.33, 3.0)) - 0.5) * 0.55 + (soft_grain(at * 0.9) - 0.5) * 1.6 / max(away, 3.0);
	float ray = (turn + wander) / 6.28318 * 11.0;
	float number = mod(floor(ray + 0.5), 11.0);
	float side = abs(ray - floor(ray + 0.5)) / 11.0 * 6.28318 * away;
	float reach = 13.0 + 15.0 * grain(vec2(number, 4.0));
	float open = (1.0 - smoothstep(reach * 0.55, reach, away)) * smoothstep(1.6, 3.0, away);
	float wide = 0.30 * open * (0.35 + 1.0 * soft_grain(at * 1.7));
	float crack = (1.0 - smoothstep(wide * 0.45, wide + 0.02, side)) * smoothstep(0.0, 0.12, open);
	float halo = exp(-side * 3.2) * open;
	float beat = pow(0.5 + 0.5 * sin(away * 0.42 - TIME * (1.2 + unrest)), 4.0);
	float power = 0.30 + 0.45 * unrest + 0.75 * beat;
	EMISSION = (mix(spark, pale, crack * 0.6) * crack * 0.95 + spark * halo * 0.11) * power * (1.0 - steep);
	vec3 color = land.color * air_footing(place);
	ALBEDO = color * (1.0 - crack * 0.85 * (1.0 - steep));
	ROUGHNESS = clamp(land.rough, 0.3, 1.0);
	SPECULAR = 0.32;
	AO = mix(1.0, smoothstep(0.02, 0.55, land.height), 0.5);
	AO_LIGHT_AFFECT = 0.35;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
