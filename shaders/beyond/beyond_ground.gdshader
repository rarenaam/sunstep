shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// The island of The Beyond: wet flagstones, dark moss, obsidian cliffs, and
// veins of magic that flow towards the circle. Attributes as in ground.gdshader.

uniform sampler2DArray land_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray land_relief : filter_linear_mipmap_anisotropic, repeat_enable;

const float FLAGSTONE = 0.0;
const float SOIL = 1.0;
const float TURF = 2.0;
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
	vec2 near_at = at - MIDDLE;
	float broad = soft_grain(at * 0.19 + 5.0);
	float middle = soft_grain(at * 0.71);
	float small = soft_grain(at * 2.9);
	float rough_edge = (middle - 0.5) * 0.55 + (small - 0.5) * 0.30;
	bool bare = COLOR.a < 0.5;
	float steep = bare ? 1.0 : 1.0 - smoothstep(0.62, 0.80, outward.y + (small - 0.5) * 0.14);
	float puddle = 0.0;
	float wet = 0.0;
	Layer land = Layer(vec3(0.0), 0.0, vec2(0.0), 1.0);
	if (steep < 0.999) {
		float path = smoothstep(0.55, -0.30, UV.x + rough_edge);
		land = from_above(TURF, 2.2);
		land.color = land.color * tint * vec3(1.55, 1.60, 1.65) * (0.62 + 0.40 * middle);
		Layer trodden = from_above(SOIL, 2.4);
		trodden.color *= vec3(0.26, 0.24, 0.31);
		trodden.slope *= 0.6;
		land = cover_layer(land, trodden, smoothstep(0.50, 0.70, broad * 0.6 + small * 0.4) * 0.7, 0.2);
		if (path > 0.005) {
			Layer slab = from_above(FLAGSTONE, 3.6);
			slab.color *= vec3(0.23, 0.215, 0.29) * (0.75 + 0.5 * middle);
			land = cover_layer(land, slab, path, 0.16);
		}
		float bed = smoothstep(0.30, -0.35, UV.y + rough_edge * 0.6);
		land.color = mix(land.color, land.color * vec3(0.30, 0.28, 0.42), bed);
		float level = 0.40 + (broad - 0.5) * 0.36 + (middle - 0.5) * 0.18;
		puddle = smoothstep(0.045, -0.045, land.height - level) * max(path, 0.45 * smoothstep(0.62, 0.8, broad)) * smoothstep(0.90, 0.97, outward.y) * (1.0 - bed);
		wet = max(bed, mix(0.18, 0.96, path) * smoothstep(0.10, 0.55, broad * 0.5 + middle * 0.5));
	}
	float relief = 1.0 - 0.45 * wet;
	vec3 normal = normalize(vec3(outward.x + land.slope.x * relief, max(outward.y, 0.05), outward.z - land.slope.y * relief));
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
		float worn = x.rough * share.x + z.rough * share.z + y.rough * share.y;
		vec3 bent = vec3(z.slope.x * share.z + y.slope.x * share.y, x.slope.y * share.x + z.slope.y * share.z, x.slope.x * share.x - y.slope.y * share.y);
		float band = soft_grain(vec2(place.y * 0.7 + sin(place.x * 0.23 + place.z * 0.27), 3.0));
		vec3 stone = paint * vec3(0.50, 0.44, 0.68) * mix(0.55, 1.05, band);
		// Moss hangs over the rim, and water runs down below it.
		float ledge = smoothstep(0.20, 0.75, outward.y + bent.y * 0.6) * smoothstep(0.35, 0.65, small * 0.4 + middle * 0.6);
		stone = mix(stone, vec3(0.050, 0.058, 0.040) * (0.5 + high), ledge * 0.8);
		float column = soft_grain(vec2((place.x + place.z) * 0.8, place.y * 0.09));
		land.color = mix(land.color, stone, steep);
		land.height = mix(land.height, high, steep);
		land.rough = mix(land.rough, worn, steep);
		normal = normalize(mix(normal, normalize(outward + bent * 1.35), steep));
		wet = mix(wet, 0.35 + 0.5 * smoothstep(0.5, 0.75, column), steep);
	}
	vec3 color = land.color * (1.0 - wet * 0.42);
	float rough = mix(land.rough, 0.30, wet * 0.80);
	if (puddle > 0.001) {
		vec2 ring = drop_rings(at, 0.42) * 0.8;
		color = mix(color, color * 0.35, puddle);
		rough = mix(rough, 0.05, puddle);
		normal = normalize(mix(normal, vec3(ring.x, 1.0, ring.y), puddle));
	}

	// Veins: thin seams of one noise, brighter where a pulse passes by on its
	// way to the circle.
	float away = length(near_at);
	vec2 bend = at * 0.42 + vec2(soft_grain(at * 0.8 + 7.0), soft_grain(at * 0.8 - 3.0)) * 1.1 + place.y * 0.4;
	float seam = abs(soft_grain(bend) - 0.5);
	float crack = (1.0 - smoothstep(0.003, 0.024, seam)) * smoothstep(0.44, 0.58, soft_grain(at * 0.17 + 11.0));
	float glow = exp(-seam * 26.0) * smoothstep(0.44, 0.58, soft_grain(at * 0.17 + 11.0));
	float beat = pow(0.5 + 0.5 * sin(away * 0.55 + rain_beat.w * 2.0 + TIME * 1.1), 3.0);
	float power = (0.30 + 0.90 * beat) * (0.55 + 0.75 * awakening.w) * awakening.z;
	float wave = wave_at(at);
	vec3 magic = magic_tint(at, 0.25);
	EMISSION = magic * (crack * 1.15 + glow * 0.16) * power * (1.0 - puddle * 0.5)
		+ mix(BLUE, PALE_BLUE, 0.3) * wave * (0.35 + 0.8 * land.height + crack * 2.0);
	color *= air_footing(place);
	ALBEDO = color * (1.0 - crack * 0.6);
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = mix(0.32, 0.5, puddle);
	AO = mix(1.0, smoothstep(0.02, 0.55, land.height), 0.5 * (1.0 - puddle));
	AO_LIGHT_AFFECT = 0.35;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
