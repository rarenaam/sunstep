shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// The islands: turf, paved paths, shores and cliffs. COLOR.rgb is the green of
// the turf, or the tone of the rock where COLOR.a is 0. UV holds the meters to
// the edge of the path and of the water, UV2 those to the cliff and the paving.

uniform sampler2DArray land_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray land_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D water_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 cliff_tint : source_color = vec3(0.80, 0.76, 0.80);

const float FLAGSTONE = 0.0;
const float SOIL = 1.0;
const float TURF = 2.0;
const float ROCK = 3.0;
const float SAND = 4.0;
const float LEAVES = 5.0;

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
	float broad = soft_grain(at * 0.16 + 5.0);
	float middle = soft_grain(at * 0.71);
	float small = soft_grain(at * 2.9);
	float rough_edge = (middle - 0.5) * 0.55 + (small - 0.5) * 0.30;

	float steep = 1.0 - smoothstep(0.60, 0.76, outward.y + (small - 0.5) * 0.14);
	bool bare = COLOR.a < 0.5;
	if (bare) {
		steep = 1.0;
	}
	float puddle = 0.0;
	float wet = 0.0;
	Layer land = Layer(vec3(0.0), 0.0, vec2(0.0), 1.0);
	if (steep < 0.999) {
		float path = smoothstep(0.42, -0.34, UV.x + rough_edge);
		float shore = smoothstep(1.35, 0.15, UV.y + rough_edge);
		if (path < 0.995) {
			land = from_above(TURF, 2.4);
			// The texture brings light and dark, the tint the color.
			land.color = land.color * tint * vec3(3.80, 3.72, 3.1) * (0.80 + 0.36 * middle);
			float fallen = smoothstep(0.60, 0.74, broad * 0.7 + small * 0.3) * 0.85;
			if (fallen > 0.01) {
				land = cover_layer(land, from_above(LEAVES, 2.8), fallen, 0.22);
			}
		}
		if (path > 0.005) {
			Layer trodden = from_above(SOIL, 2.6);
			trodden.color *= 0.80 + 0.30 * middle;
			float paved = smoothstep(0.92, 0.50, broad * 0.45 + middle * 0.55 + (1.0 - UV2.y) * 0.62) * smoothstep(0.10, -0.40, UV.x + rough_edge * 0.6);
			if (paved > 0.005) {
				trodden = cover_layer(trodden, from_above(FLAGSTONE, 4.3), paved, 0.16);
			}
			land = cover_layer(land, trodden, path, 0.20);
		}
		if (shore > 0.005) {
			land = cover_layer(land, from_above(SAND, 2.7), shore, 0.18);
			land.slope *= 1.0 - 0.6 * smoothstep(-0.3, -1.6, UV.y);
			wet = smoothstep(0.75, -0.15, UV.y + (small - 0.5) * 0.3) * 0.9;
		}
		// Rain stays in the low spots of a path.
		float level = dampness * 0.46 + (broad - 0.5) * 0.30 + (middle - 0.5) * 0.16;
		puddle = smoothstep(0.035, -0.035, land.height - level) * path * (1.0 - shore) * smoothstep(0.90, 0.97, outward.y);
		wet = max(wet, dampness * mix(0.35, 0.95, path) * smoothstep(0.25, 0.62, broad * 0.5 + middle * 0.5 + 0.12));
	}
	vec3 normal = normalize(vec3(outward.x + land.slope.x, max(outward.y, 0.05), outward.z - land.slope.y));

	if (steep > 0.001) {
		// Rock, projected from two sides and from above on ledges.
		vec3 share = pow(abs(outward), vec3(5.0));
		share.y *= 0.8;
		share /= share.x + share.y + share.z;
		vec2 uvx = place.zy * vec2(1.0, -1.0) / 6.4 + 0.37;
		vec2 uvz = place.xy * vec2(1.0, -1.0) / 6.4;
		vec2 uvy = place.xz / 6.4;
		Layer x = read_layer(land_color, land_relief, uvx, ROCK, dFdx(uvx), dFdy(uvx));
		Layer z = read_layer(land_color, land_relief, uvz, ROCK, dFdx(uvz), dFdy(uvz));
		Layer rock = Layer(x.color * share.x + z.color * share.z, x.height * share.x + z.height * share.z, vec2(0.0), x.rough * share.x + z.rough * share.z);
		vec3 bent = vec3(z.slope.x * share.z, x.slope.y * share.x + z.slope.y * share.z, x.slope.x * share.x);
		if (share.y > 0.02) {
			Layer y = read_layer(land_color, land_relief, uvy, ROCK, dFdx(uvy), dFdy(uvy));
			rock.color += y.color * share.y;
			rock.height += y.height * share.y;
			rock.rough += y.rough * share.y;
			bent += vec3(y.slope.x, 0.0, -y.slope.y) * share.y;
		}
		// Layers from the time the islands were one world.
		float bend = sin(place.x * 0.23 + place.z * 0.27) * 0.9 + soft_grain(at * 0.35) * 1.3;
		float band = soft_grain(vec2(place.y * 0.62 + bend, 3.0)) * 0.6 + soft_grain(vec2(place.y * 1.9 + bend * 1.7, 9.0)) * 0.4;
		float column = soft_grain(vec2((place.x + place.z) * 0.55, place.y * 0.07));
		vec3 stone = rock.color * (bare ? tint * 2.9 : cliff_tint * 1.35);
		stone *= mix(vec3(0.72, 0.70, 0.80), vec3(1.22, 1.12, 1.02), band) * (0.70 + 0.45 * column);
		// Moss and grass hang over the upper rim and settle on ledges.
		float ledge = smoothstep(0.25, 0.75, outward.y + bent.y * 0.5 + (rock.height - 0.5) * 0.4) + (bare ? 0.0 : 0.25 * smoothstep(0.5, 0.9, column));
		stone = mix(stone, vec3(0.105, 0.135, 0.042) * (0.6 + rock.height), clamp(ledge, 0.0, 1.0) * 0.75 * smoothstep(0.3, 0.6, small * 0.5 + middle * 0.5));
		vec3 cliff_normal = normalize(outward + bent * 1.15);
		land.color = mix(land.color, stone, steep);
		land.height = mix(land.height, rock.height, steep);
		land.rough = mix(land.rough, rock.rough, steep);
		normal = normalize(mix(normal, cliff_normal, steep));
		wet = mix(wet, dampness * 0.35 * smoothstep(0.55, 0.8, column), steep);
	}

	vec3 color = land.color;
	float rough = land.rough;
	color *= 1.0 - wet * 0.46;
	// Nothing shines below the surface.
	rough = mix(rough, 0.20, wet * 0.86 * smoothstep(-1.0, -0.2, UV.y));
	if (puddle > 0.001) {
		color = mix(color, color * 0.42 + vec3(0.004, 0.006, 0.009), puddle);
		rough = mix(rough, 0.045, puddle);
		vec2 ripple = vec2(sin(at.x * 7.0 + TIME * 1.1 + sin(at.y * 5.0)), cos(at.y * 8.0 - TIME * 0.9 + sin(at.x * 6.0))) * 0.006;
		normal = normalize(mix(normal, vec3(ripple.x, 1.0, ripple.y), puddle));
	}

	if (living < 9000.0) {
		float ragged = (middle - 0.5) * 2.4 + (soft_grain(at * 0.45) - 0.5) * 4.0;
		float lost = essence_lost(at, ragged);
		// Cracks run through drained ground. Two noises keep them apart.
		vec2 bent = at * 0.62 + vec2(soft_grain(at * 0.9 + 7.0), soft_grain(at * 0.9 - 3.0)) * 1.5 + place.y * 0.35;
		float seam = abs(soft_grain(bent) - 0.5);
		float crack = (1.0 - smoothstep(0.004, 0.035, seam)) * smoothstep(0.42, 0.62, soft_grain(at * 0.20 + 11.0));
		float beat = 0.72 + 0.28 * sin(TIME * 1.7 + at.x * 0.31 + at.y * 0.23);
		color = mix(color, essence_ash(color) * (1.0 - crack * 0.5), lost);
		EMISSION = NULL_LIGHT * crack * lost * lost * beat * 0.85 + ESSENCE_LIGHT * essence_front(at, ragged) * 0.42 * COLOR.a;
	}
	if (UV.y < 0.0 && !bare) {
		// Light that the waves gather on the bed.
		float one = texture(water_relief, at * 0.20 + vec2(TIME * 0.021, -TIME * 0.013)).a;
		float two = texture(water_relief, at * 0.16 - vec2(TIME * 0.016, TIME * 0.019) + 0.4).a;
		float web = min(one, two) * 1.5 + one * two;
		color *= 1.0 + (web * 0.80 - 0.11) * smoothstep(-0.7, -2.4, UV.y);
	}
	color *= air_footing(place);
	ALBEDO = color;
	ROUGHNESS = clamp(rough, 0.04, 1.0);
	SPECULAR = 0.45;
	AO = mix(1.0, smoothstep(0.02, 0.55, land.height), 0.45 * (1.0 - puddle));
	AO_LIGHT_AFFECT = 0.35;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
