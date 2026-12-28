shader_type spatial;
render_mode diffuse_lambert_wrap, specular_schlick_ggx;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// People: skin, hair, knitwear, denim and hard parts such as shoes. CUSTOM0
// holds the place of a vertex at rest and what it is made of, CUSTOM1 its
// normal at rest (see OutfitFinish). COLOR is linear.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;

// A plane that hides everything behind it, for whoever is halfway through a rift.
instance uniform vec4 cut = vec4(0.0);

const float CLOTH = 4.0;
const float BARK = 7.0;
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
	// The pattern lies on the body from the front, from the side or from above.
	vec2 uv = share.z >= share.x && share.z >= share.y ? rest.xy : (share.x >= share.y ? rest.zy : rest.xz);
	vec2 dx = dFdx(rest.xy) * step(share.x, share.z) + dFdx(rest.zy) * step(share.z, share.x);
	vec2 dy = dFdy(rest.xy) * step(share.x, share.z) + dFdy(rest.zy) * step(share.z, share.x);
	uv.y = -uv.y;
	dx.y = -dx.y;
	dy.y = -dy.y;
	// Dyes a little less loud than the paint in the models.
	vec3 color = mix(vec3(dot(tint, vec3(0.25, 0.60, 0.15))), tint, 0.86);
	vec3 through = vec3(0.0);
	float rough = 0.72;
	float shine = 0.35;
	float fuzz = 0.5;
	// Light from all around, so nobody turns into a silhouette in the shade.
	float fill = 0.42;
	if (stuff < 0.5) {
		// Skin lets a little light through.
		rough = 0.52;
		shine = 0.38;
		color *= 0.94 + 0.10 * soft_grain(rest.xy * 9.0 + rest.z * 7.0);
		through = vec3(0.34, 0.085, 0.045) * tint.r;
		fuzz = 0.35;
		fill = 1.05;
	} else if (stuff < 1.5) {
		// Locks of hair, long from the crown down.
		vec2 lock = uv * vec2(4.2, 0.9);
		Layer hair = read_layer(craft_color, craft_relief, lock, BARK, dx * vec2(4.2, 0.9), dy * vec2(4.2, 0.9));
		color *= 0.55 + hair.height * 0.85;
		NORMAL = bump(NORMAL, VERTEX, uv, vec2(hair.slope.x, hair.slope.y * 0.3) * 0.75);
		rough = 0.42 + 0.25 * hair.rough;
		shine = 0.45;
		fuzz = 0.9;
	} else if (stuff < 3.5) {
		float tiles = stuff < 2.5 ? 2.3 : 3.4;
		Layer weave = read_layer(craft_color, craft_relief, uv * tiles, CLOTH, dx * tiles, dy * tiles);
		// Broad folds, and fibers that show close by.
		float fold = soft_grain(rest.xy * vec2(5.0, 11.0) + rest.z * 6.0) * 0.6 + soft_grain(rest.xy * vec2(12.0, 23.0) - rest.z * 15.0) * 0.4;
		color *= (0.62 + weave.color.g * 0.80) * (0.80 + 0.36 * fold);
		// Black cloth is never quite black.
		color += vec3(0.020, 0.021, 0.026) * (0.5 + fold);
		NORMAL = bump(NORMAL, VERTEX, uv, weave.slope * 0.85 + vec2(0.0, fold - 0.5) * 0.30);
		rough = 0.86;
		shine = 0.22;
		fuzz = stuff < 2.5 ? 1.0 : 0.55;
	} else {
		rough = 0.38;
		shine = 0.5;
		color *= 0.94 + 0.08 * soft_grain(rest.xy * 14.0 + rest.z * 11.0);
		fuzz = 0.4;
	}
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
	// The low sun draws a line around whoever stands in front of it.
	float behind = max(dot(-eye, sun_way), 0.0);
	EMISSION = (color * 0.65 + 0.05) * sun_tint * pow(edge, 3.0) * (0.10 + 0.90 * behind) * fuzz * 0.9
		+ color * shade_tint * (fill + pow(edge, 2.0) * 0.45 * fuzz);
	ALBEDO = color;
	BACKLIGHT = through;
	ROUGHNESS = rough;
	SPECULAR = shine;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
