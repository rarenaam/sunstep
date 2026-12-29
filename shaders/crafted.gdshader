shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Everything built: stone, timber, plaster, roofs, paint. One material for all
// of it. COLOR.rgb is the tint in sRGB, COLOR.a the kind of surface (Surfaces.gd).
// UV counts meters along the piece. UV2.x runs up to 1 on worn edges.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;

const float MOSS = 6.0;
const int GLASS = 14;
const int LAMP = 15;
// Tiles per meter, how deep the relief looks, and how much moss may grow.
const vec3 KIND[16] = {
	vec3(0.95, 1.0, 0.35), vec3(0.62, 1.0, 1.0), vec3(0.42, 1.0, 0.22), vec3(0.85, 1.0, 0.55),
	vec3(1.10, 0.8, 0.0), vec3(1.20, 1.0, 0.0), vec3(0.90, 1.0, 0.0), vec3(0.70, 1.0, 0.50),
	vec3(0.95, 1.0, 0.12), vec3(0.55, 1.0, 0.0), vec3(1.0, 1.0, 0.0), vec3(1.0, 1.0, 0.0),
	vec3(1.0, 1.0, 0.0), vec3(1.0, 1.0, 0.0), vec3(1.5, 0.3, 0.0), vec3(1.0, 0.0, 0.0)};

varying flat int kind;
varying vec3 tint;
varying vec3 place;
// Where the weather looks at a piece. It moves along with a stone that moves.
varying vec3 worn_at;
varying vec3 worn_up;

uniform bool loose = false;
uniform vec3 origin = vec3(0.0);
varying vec3 up_way;

void vertex() {
	kind = int(COLOR.a * 255.0 + 0.5);
	tint = mix(COLOR.rgb / 12.92, pow((COLOR.rgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, COLOR.rgb));
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_way = (MODEL_NORMAL_MATRIX * NORMAL);
	worn_at = loose ? VERTEX + origin : place;
	worn_up = loose ? NORMAL : up_way;
}

void fragment() {
	vec3 traits = KIND[clamp(kind, 0, 15)];
	vec2 uv = UV * traits.x;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	float index = kind > 9 ? 8.0 : float(kind);
	Layer face = read_layer(craft_color, craft_relief, uv, index, dx, dy);
	vec3 color = tint * face.color * 2.0;
	float rough = face.rough;
	vec2 slope = face.slope * traits.y;
	float upward = normalize(up_way).y;

	// Broad patches keep neighbors apart: sun, rain and years on every wall.
	float patch = soft_grain(worn_at.xz * 0.9 + worn_at.y * vec2(0.7, 0.5));
	float fine = soft_grain(worn_at.xz * 4.1 + worn_at.y * vec2(3.1, 2.7));
	color *= 0.84 + 0.30 * patch;

	// Edges lose their paint and catch the light.
	float edge = smoothstep(0.30, 0.95, UV2.x + (face.height - 0.5) * 0.5 + (fine - 0.5) * 0.5);
	color = mix(color, color * 1.18 + 0.022, edge * 0.55);

	float moss = traits.z * smoothstep(0.30, 0.85, normalize(worn_up).y) * smoothstep(0.52, 0.80, patch * 0.62 + fine * 0.38 + (0.5 - face.height) * 0.35);
	if (moss > 0.01) {
		Layer green = read_layer(craft_color, craft_relief, UV * 1.1, MOSS, dFdx(UV) * 1.1, dFdy(UV) * 1.1);
		vec3 shade = vec3(0.135, 0.175, 0.052) * green.color * 2.0;
		color = mix(color, shade, moss * 0.85);
		slope = mix(slope, green.slope, moss);
		rough = mix(rough, 0.95, moss);
	}

	// Damp wood and stone are darker and shine where they lie flat.
	float wet = dampness * smoothstep(0.35, 0.95, upward) * (0.45 + 0.55 * smoothstep(0.35, 0.7, patch));
	color *= 1.0 - wet * 0.38;
	rough = mix(rough, 0.24, wet * (1.0 - moss) * 0.80);

	float lost = 0.0;
	if (living < 9000.0) {
		float ragged = sin(place.y * 1.3) * 0.5 + (fine - 0.5);
		lost = essence_lost(place.xz, ragged);
		color = mix(color, essence_ash(color), lost * 0.92);
		EMISSION = ESSENCE_LIGHT * essence_front(place.xz, ragged) * 0.22;
	}
	if (upward > 0.3) {
		color *= air_footing(place);
	}
	ALBEDO = color;
	METALLIC = kind == 5 ? 0.75 : 0.0;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	SPECULAR = 0.42;
	AO = mix(1.0, smoothstep(0.05, 0.62, face.height), 0.42);
	AO_LIGHT_AFFECT = 0.35;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
	NORMAL = bump(NORMAL, VERTEX, uv, slope);

	if (kind == GLASS) {
		// A room with a lamp somewhere behind the pane.
		float warmth = 0.62 + 0.38 * soft_grain(floor(place.xz * 1.7) + 3.0);
		vec2 pane = fract(UV * 2.6 + 0.3) - 0.5;
		ALBEDO = mix(vec3(0.045, 0.065, 0.085), vec3(0.25, 0.11, 0.03), lamp_glow * 0.5);
		EMISSION = vec3(1.0, 0.47, 0.13) * lamp_glow * warmth * (1.5 - dot(pane, pane) * 1.5) * 1.5;
		ROUGHNESS = 0.16;
	} else if (kind == LAMP) {
		ALBEDO = tint;
		EMISSION = vec3(1.0, 0.56, 0.18) * lamp_glow * 5.2;
		ROUGHNESS = 0.25;
	}
}
