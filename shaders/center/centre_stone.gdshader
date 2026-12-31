shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/center/centre_air.gdshaderinc"
// Everything at The Center that is not crystal: stone, brass, trees, banners,
// the light in the paving and the worlds far away. COLOR.rgb is the tint in
// sRGB, COLOR.a the kind (see tools/bake_centre.gd). UV2.x is how far the wind
// moves it, UV2.y how much of the sky it sees.

uniform sampler2D gneiss : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gneiss_relief : filter_linear_mipmap_anisotropic, repeat_enable;
// How restless the crystal is, from 0 to 1.
uniform float unrest = 0.3;
// A ring of light that runs out over the floor, in meters from the middle.
uniform float surge = 1000.0;
uniform vec3 surge_tint : source_color = vec3(0.30, 0.85, 1.0);
uniform vec3 middle = vec3(2000.0, 12.0, -200.0);
// The light of the crystal on whatever faces it.
uniform vec3 heart_tint : source_color = vec3(0.16, 0.68, 1.0);

const int STONE = 0;
const int BRASS = 1;
const int METAL = 2;
const int LEAF = 3;
const int CLOTH = 5;
const int THREAD = 6;
const int FAULT = 7;
const int SCRIPT = 8;
const int LANTERN = 9;
const int SPARK = 10;
const int FAR = 11;
const int MOSS = 12;

varying flat int kind;
varying vec3 tint;
varying vec3 place;
varying vec3 seat;
varying vec3 seat_way;
varying vec3 out_way;

void vertex() {
	kind = int(COLOR.a * 255.0 + 0.5);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	seat = VERTEX;
	seat_way = NORMAL;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (UV2.x > 0.0) {
		vec3 push;
		if (kind == LEAF) {
			// Whole tufts nod, each in its own time.
			float own = dot(floor(place / 1.3), vec3(1.7, 2.3, 3.1));
			push = vec3(sin(TIME * 1.1 + own), 0.6 * sin(TIME * 1.7 + own * 1.3), cos(TIME * 0.9 + own)) * 0.045;
		} else {
			float phase = dot(place.xz, vec2(0.55, 0.42));
			float fold = sin(TIME * 2.1 + phase - UV2.x * 3.4);
			push = vec3(0.8, 0.10, 0.6) * (0.28 + 0.36 * fold) * UV2.x * UV2.x * (0.8 + 0.5 * unrest);
		}
		place += push;
		VERTEX += inverse(mat3(MODEL_MATRIX)) * push;
	}
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	vec3 outward = normalize(out_way) * (FRONT_FACING ? 1.0 : -1.0);
	vec3 color = tint;
	vec3 light = vec3(0.0);
	float rough = 0.75;
	float metal = 0.0;
	float shade = mix(0.32, 1.0, UV2.y);
	vec3 normal = NORMAL;
	vec3 from = place - middle;
	float away = length(from.xz);

	if (kind <= BRASS || kind == MOSS || kind == FAR) {
		vec2 uv = UV;
		if (kind == FAR || abs(UV.x) + abs(UV.y) < 0.0001) {
			vec3 side = abs(normalize(seat_way));
			uv = (side.y > max(side.x, side.z) ? seat.xz : (side.x > side.z ? seat.zy : seat.xy)) * (kind == FAR ? 0.075 : 0.30);
		}
		vec3 grain_color = texture(gneiss, uv).rgb;
		vec3 relief = texture(gneiss_relief, uv).rgb;
		normal = bump(normal, VERTEX, uv, (relief.rg * 2.0 - 1.0) * vec2(1.0, 1.0) * (kind == FAR ? 1.3 : 0.9));
		float gray = dot(grain_color, vec3(0.33));
		rough = mix(0.50, 0.92, relief.b);
		// No two parts of an old wall look the same.
		float worn = soft_grain(place.xz * 0.23 + place.y * vec2(0.31, 0.17));
		if (kind == BRASS) {
			color *= 0.55 + 0.75 * gray;
			// Old brass goes green where water stays.
			float green = smoothstep(0.62, 0.86, worn * 0.7 + gray * 0.35) * 0.55;
			color = mix(color, vec3(0.045, 0.20, 0.17), green);
			metal = 0.72 * (1.0 - green);
			rough = mix(0.30, 0.56, relief.b);
			light = tint * 0.030;
		} else if (kind == FAR) {
			// Worlds that still carry what grew on them.
			vec2 home = MODEL_MATRIX[3].xz;
			float up = normalize(seat_way).y;
			vec3 turf = mix(vec3(0.070, 0.120, 0.075), vec3(0.150, 0.085, 0.125), grain(floor(home * 0.1)));
			bool rock = tint.r < 0.05;
			color = tint * grain_color * (rock ? 2.9 : 1.2);
			if (rock) {
				float band = soft_grain(vec2(seat.y * 0.22 + soft_grain(seat.xz * 0.08) * 2.0, home.x));
				color *= mix(vec3(0.62, 0.60, 0.78), vec3(1.35, 1.10, 1.05), band);
				color = mix(color, turf * (0.6 + 0.9 * worn), smoothstep(0.55, 0.85, up + (gray - 0.5) * 0.5));
			}
			// The nebula shines along their edges.
			float edge = pow(1.0 - clamp(dot(outward, eye), 0.0, 1.0), 3.0);
			light = centre_glow(outward) * (0.05 + 0.34 * edge) * shade + color * 0.10;
			rough = 0.9;
		} else {
			color = min(pow(color, vec3(0.80)), vec3(0.42)) * grain_color * 1.15 * (0.78 + 0.44 * worn);
			if (kind == STONE) {
				// Something small still grows here, away from the many feet.
				float wild = smoothstep(33.0, 46.0, away) * smoothstep(0.55, 0.9, outward.y) * smoothstep(0.52, 0.74, worn * 0.65 + soft_grain(place.xz * 2.3) * 0.35);
				color = mix(color, vec3(0.055, 0.105, 0.070) * (0.6 + 0.8 * gray), wild * 0.75);
				rough = mix(rough, 0.95, wild);
				// The floor stays calmer than whoever fights on it.
				color *= mix(vec3(1.0), vec3(0.74, 0.69, 0.67), smoothstep(0.8, 0.95, outward.y) * smoothstep(0.3, 0.1, from.y));
			}
		}
	} else if (kind == METAL || kind == THREAD) {
		metal = kind == METAL ? 0.70 : 0.38;
		rough = kind == METAL ? 0.27 : 0.46;
		light = tint * vec3(0.10, 0.075, 0.045);
	} else if (kind == LEAF) {
		color *= vec3(1.0, 1.30, 0.9) * (0.72 + 0.55 * soft_grain(seat.xz * 0.9 + seat.y));
		// Light falls through the leaves.
		light = tint * vec3(0.38, 0.42, 0.10) * (0.6 + 0.9 * pow(max(dot(-outward, sun_way), 0.0), 1.5)) * shade;
		rough = 0.82;
	} else if (kind == CLOTH) {
		color *= 0.85 + 0.3 * soft_grain(seat.xy * 6.0);
		light = color * 0.12;
	} else if (kind == FAULT || kind == SCRIPT) {
		// The light in the stone beats along with the crystal, from the inside out.
		float beat = pow(0.5 + 0.5 * sin(away * 0.22 - TIME * (1.0 + 1.4 * unrest)), 3.0);
		float flicker = mix(1.0, 0.65 + 0.35 * soft_grain(vec2(TIME * 9.0, away)), unrest * 0.6);
		float power = kind == FAULT ? 0.45 + 1.1 * beat : 0.30 + 0.70 * beat;
		light = vec3(0.0, 0.52, 0.66) * power * (0.75 + 0.9 * unrest) * flicker;
		rough = 0.34;
	} else if (kind == LANTERN) {
		float own = grain(floor(seat.xz * 0.9 + seat.y * 0.7));
		light = vec3(1.0, 0.40, 0.09) * (1.35 + 0.5 * sin(TIME * (0.6 + own) + own * 40.0));
	} else if (kind == SPARK) {
		float own = grain(floor(seat.xz * 0.7));
		light = vec3(0.55, 0.80, 1.0) * (0.9 + 0.7 * sin(TIME * (0.8 + own * 1.7) + own * 30.0));
	}

	if (kind != FAR && kind != SPARK) {
		// The whole nebula is a lamp: blue from above, violet from below.
		light += color * mix(vec3(0.17, 0.13, 0.27), vec3(0.30, 0.38, 0.56), outward.y * 0.5 + 0.5) * (0.35 + 0.65 * shade) * (1.0 - 0.6 * metal);
		vec3 toward = middle + vec3(0.0, 15.0, 0.0) - place;
		float gap = length(toward);
		float facing = max(dot(outward, toward / gap), 0.0);
		light += heart_tint * color * facing * shade * (60.0 / (30.0 + gap * gap * 0.14)) * (0.55 + 0.45 * unrest) * (0.9 + 0.1 * sin(TIME * 1.4));
		// A wave begins: one ring of light runs over the floor.
		float ring = (away - surge) * 0.55;
		float bright = exp(-ring * ring) * smoothstep(48.0, 20.0, surge) * smoothstep(3.0, -0.5, from.y);
		light += surge_tint * bright * (kind == FAULT || kind == SCRIPT ? 3.0 : (kind == BRASS || kind == METAL ? 0.8 : 0.16));
		color *= air_footing(place);
	}
	ALBEDO = color;
	EMISSION = light;
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = 0.36;
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
	NORMAL = normal;
	FOG = centre_air(place, CAMERA_POSITION_WORLD);
}
