shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx, cull_disabled;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// The runner. Folds, seams and pores come from textures, the dye of the hoodie
// from the colors of the vertices, so every player keeps a color of their own.
// CUSTOM0 holds the place of a vertex at rest and what it is made of, CUSTOM1
// its normal at rest (see OutfitFinish).

uniform sampler2D outfit_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D outfit_normal : hint_normal, filter_linear_mipmap_anisotropic;
// Shade in the folds, roughness, and how much of the dye shows.
uniform sampler2D outfit_traits : filter_linear_mipmap_anisotropic;
uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;

// A plane that hides everything behind it, for whoever is halfway through a rift.
instance uniform vec4 cut = vec4(0.0);

const float CLOTH = 4.0;

// Compatibility takes ALBEDO, EMISSION and colors from textures as sRGB. The
// sums here are linear, so colors are converted on the way in and out.
vec3 to_linear(vec3 c) {
	return OUTPUT_IS_SRGB ? mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c)) : c;
}

vec3 from_linear(vec3 c) {
	return OUTPUT_IS_SRGB ? mix(c * 12.92, 1.055 * pow(max(c, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c)) : c;
}

varying vec3 rest;
varying vec3 facing;
varying flat float stuff;
varying vec3 place;
varying vec3 tint;

void vertex() {
	rest = CUSTOM0.xyz;
	stuff = CUSTOM0.w;
	facing = CUSTOM1.xyz;
	tint = COLOR.rgb;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (dot(place, cut.xyz) > cut.w + 0.0001) {
		discard;
	}
	vec3 share = abs(normalize(facing));
	vec2 uv = share.z >= share.x && share.z >= share.y ? rest.xy : (share.x >= share.y ? rest.zy : rest.xz);
	vec2 dx = dFdx(rest.xy) * step(share.x, share.z) + dFdx(rest.zy) * step(share.z, share.x);
	vec2 dy = dFdy(rest.xy) * step(share.x, share.z) + dFdy(rest.zy) * step(share.z, share.x);
	uv.y = -uv.y;
	dx.y = -dx.y;
	dy.y = -dy.y;
	// Fine patterns fade before they start to flicker.
	float near = 1.0 - smoothstep(3.5, 11.0, distance(place, CAMERA_POSITION_WORLD));

	vec3 color;
	vec3 through = vec3(0.0);
	float rough = 0.5;
	float shine = 0.4;
	float fuzz = 0.4;
	float open = 1.0;
	float fill = 0.20;
	if (stuff > 0.5 && stuff < 1.5) {
		// Hair: UV runs along the lock, in meters.
		float strand = soft_grain(vec2(UV.x * 1500.0, UV.y * 9.0)) * 0.6 + soft_grain(vec2(UV.x * 3700.0, UV.y * 21.0)) * 0.4;
		strand = mix(0.5, strand, 0.25 + 0.75 * near);
		color = mix(vec3(dot(tint, vec3(0.25, 0.60, 0.15))), tint, 0.62) * (0.20 + 0.50 * strand);
		NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
		NORMAL = normalize(NORMAL + TANGENT * (strand - 0.5) * 0.55);
		rough = 0.50 + 0.18 * strand;
		shine = 0.42;
		fuzz = 0.5;
		open = clamp(0.35 + dot(tint, vec3(4.0)), 0.35, 1.0);
	} else {
		vec3 paint = to_linear(texture(outfit_color, UV).rgb);
		vec3 traits = texture(outfit_traits, UV).rgb;
		// Real dye is less loud than the color it is named after.
		vec3 dye = mix(vec3(dot(tint, vec3(0.25, 0.60, 0.15))), tint, 0.80) * 0.44 + 0.005;
		color = paint * mix(vec3(1.0), dye, traits.b);
		open = max(traits.r * traits.r, 0.22);
		rough = traits.g;
		NORMAL_MAP = texture(outfit_normal, UV).rgb;
		NORMAL_MAP_DEPTH = stuff > 1.5 && stuff < 3.5 ? 1.7 : 1.0;
		if (stuff < 0.5) {
			color *= vec3(0.80, 0.77, 0.76);
			through = vec3(0.13, 0.040, 0.022) * color.r;
			shine = 0.38;
			fuzz = 0.35;
			fill = 0.50;
		} else if (stuff < 3.5) {
			// Yarn that shows close by.
			float tiles = stuff < 2.5 ? 5.0 : 7.0;
			Layer weave = read_layer(craft_color, craft_relief, uv * tiles, CLOTH, dx * tiles, dy * tiles);
			color *= mix(1.0, 0.70 + weave.color.g * 0.62, 0.35 + 0.55 * near);
			fill = 0.13;
			shine = 0.20;
			fuzz = stuff < 2.5 ? 1.0 : 0.6;
		}
	}
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	// The low sun draws a line around whoever stands in front of it, and the
	// sky a faint one around everybody.
	float behind = max(dot(-eye, sun_way), 0.0);
	vec3 glow = (color * 0.65 + 0.03) * mix(sun_tint, glow_tint, 0.35) * pow(edge, 3.0) * (0.10 + 0.90 * behind) * fuzz * open
		+ color * shade_tint * (fill + pow(edge, 2.0) * 0.45 * fuzz) * open;
	EMISSION = from_linear(glow);
	ALBEDO = from_linear(color * mix(1.0, open, 0.60));
	AO = open;
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = through;
	ROUGHNESS = rough;
	SPECULAR = shine;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
