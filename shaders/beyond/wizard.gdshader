shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
#include "res://shaders/beyond/beyond.gdshaderinc"
// The wizard. COLOR is the tint in linear light, UV.x how far a point moves in
// the wind, UV2.x the kind of material and UV2.y how open its surroundings are
// (see tools/wizard_game.py).

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;
// How awake he is: his eyes and the thread in his clothes.
uniform float power = 0.6;
uniform float breeze = 1.0;

const int CLOTH = 0;
const int SKIN = 1;
const int HAIR = 2;
const int TRIM = 3;
const int METAL = 4;
const int GEM = 5;
const int WOOD = 6;
const int EYE = 7;
const int IRIS = 8;

varying flat int kind;
varying vec3 place;
varying vec3 seat;
varying vec3 out_way;

void vertex() {
	kind = int(UV2.x * 16.0);
	seat = VERTEX;
	float slack = UV.x * breeze;
	float beat = TIME * (0.35 + 0.65 * rain_beat.y);
	float round_at = atan(VERTEX.x, VERTEX.z);
	float wave = sin(beat * 1.5 + round_at * 3.0 - VERTEX.y * 5.0) + 0.5 * sin(beat * 2.7 + round_at * 7.0 + VERTEX.y * 9.0);
	vec3 away = normalize(vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.0001));
	VERTEX += (away * wave * 0.022 + vec3(0.0, sin(beat * 1.1 + round_at * 5.0) * 0.012, 0.0)) * slack;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	out_way = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float open = UV2.y;
	// Back to the way the inspector shows colors: the renderer reads them so.
	vec3 tint = pow(COLOR.rgb, vec3(1.0 / 2.2));
	vec3 color = tint;
	float rough = 0.8;
	float metal = 0.0;
	vec3 light = vec3(0.0);
	vec3 share = pow(abs(normalize(out_way)), vec3(4.0));
	vec2 uv = share.x > share.y && share.x > share.z ? seat.zy : (share.y > share.z ? seat.xz : seat.xy);
	if (kind == CLOTH) {
		vec2 weave = uv * 4.2;
		Layer cloth = read_layer(craft_color, craft_relief, weave, 4.0, dFdx(weave), dFdy(weave));
		color = tint * tint * 2.0 * (0.45 + cloth.color * 1.1) * (0.86 + 0.28 * soft_grain(seat.xy * 9.0 + seat.z * 7.0));
		NORMAL = bump(NORMAL, VERTEX, weave, cloth.slope * 0.7);
		rough = 0.86;
		// Damp from the rain on what lies flat.
		float wet = smoothstep(0.3, 0.9, out_way.y) * 0.5;
		color *= 1.0 - 0.3 * wet;
		rough = mix(rough, 0.42, wet);
		BACKLIGHT = tint * 0.25;
	} else if (kind == SKIN) {
		color = tint * (0.92 + 0.14 * soft_grain(seat.xy * 160.0 + seat.z * 90.0));
		rough = 0.50;
		// Light that gets under the skin.
		BACKLIGHT = vec3(0.36, 0.12, 0.08);
	} else if (kind == HAIR) {
		float strand = soft_grain(vec2(uv.x * 240.0, uv.y * 14.0));
		color = tint * (0.70 + 0.42 * strand);
		rough = 0.45;
		BACKLIGHT = tint * 0.5;
	} else if (kind == TRIM) {
		float run = 0.55 + 0.45 * sin(TIME * 1.1 - seat.y * 7.0 + seat.x * 3.0);
		metal = 0.65;
		rough = 0.34;
		light = magic_tint(place.xz, 0.25) * power * (0.20 + 0.42 * run) * awakening.z;
	} else if (kind == METAL) {
		metal = 0.8;
		rough = 0.30;
	} else if (kind == GEM) {
		color = tint * 0.4;
		light = magic_tint(place.xz, 0.2 + 0.6 * tint.g) * (0.55 + 0.75 * power) * awakening.z;
		rough = 0.12;
	} else if (kind == WOOD) {
		vec2 grain_uv = vec2(uv.x * 3.0, uv.y * 1.2);
		Layer bark = read_layer(craft_color, craft_relief, grain_uv, 0.0, dFdx(grain_uv), dFdy(grain_uv));
		color = tint * tint * bark.color * 2.6;
		NORMAL = bump(NORMAL, VERTEX, grain_uv, bark.slope);
		rough = 0.62;
	} else if (kind == EYE) {
		rough = 0.08;
	} else if (kind == IRIS) {
		color = tint * 0.3;
		light = magic_tint(place.xz, 0.15 + 0.7 * tint.g) * (0.5 + 1.5 * power);
		rough = 0.1;
	}
	color *= mix(0.42, 1.0, smoothstep(0.15, 0.85, open));
	// The light of the circle comes from below.
	float below = clamp(0.35 - out_way.y * 0.65, 0.0, 1.0);
	light += color * magic_tint(place.xz, 0.3) * below * open * (0.9 + 0.8 * power) * awakening.z;
	light += color * dot(shade_tint, vec3(0.33)) * 0.45 * open + mix(BLUE, PALE_BLUE, 0.3) * wave_at(place.xz) * 0.35;
	// A thin edge of light keeps him apart from the dark behind him.
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.5) * open;
	light += magic_tint(place.xz, 0.5) * rim * 0.16;
	ALBEDO = color;
	EMISSION = light;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.45;
	AO = open;
	AO_LIGHT_AFFECT = 0.5;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
