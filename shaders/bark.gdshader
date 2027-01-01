shader_type spatial;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// The skin of a tree (tools/bake_trees.gd). UV runs around and along the limb a
// place belongs to, UV2 does the same for the next one. COLOR.r is the share of
// that second limb, COLOR.g how open the place is, COLOR.b its height in parts
// of 4 meters.

uniform sampler2DArray craft_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray craft_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(0.37, 0.285, 0.225);

const float BARK = 7.0;
const float MOSS = 6.0;
varying vec3 place;
varying vec3 up_way;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up_way = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	Layer face = read_layer(craft_color, craft_relief, UV, BARK, dFdx(UV), dFdy(UV));
	vec3 normal = bump(NORMAL, VERTEX, UV, face.slope * 0.50);
	if (COLOR.r > 0.01) {
		// Where two limbs meet, the grain of one runs over into the other.
		Layer next = read_layer(craft_color, craft_relief, UV2, BARK, dFdx(UV2), dFdy(UV2));
		float share = smoothstep(0.0, 1.0, COLOR.r + (next.height - face.height) * 0.25 * COLOR.r * 2.0);
		normal = normalize(mix(normal, bump(NORMAL, VERTEX, UV2, next.slope * 0.50), share));
		face.color = mix(face.color, next.color, share);
		face.height = mix(face.height, next.height, share);
	}
	vec3 up = normalize(up_way);
	float patch = soft_grain(place.xz * 1.1 + place.y * vec2(0.8, 0.6));
	float fine = soft_grain(place.xz * 5.0 + place.y * vec2(3.1, 2.7));
	// Grooves are darker than the plates between them, but never black.
	vec3 color = tint * mix(vec3(dot(face.color, vec3(0.34))), face.color, 0.55) * 2.0;
	color = mix(color, tint * 1.35, 0.28);
	color *= mix(0.80, 1.06, smoothstep(0.05, 0.75, face.height)) * (0.86 + 0.28 * patch);
	color = mix(color, color * vec3(1.16, 1.14, 1.08) + 0.012, smoothstep(0.55, 0.9, face.height) * 0.6);

	// Moss creeps up from the roots and lies on top of the branches.
	float low = smoothstep(0.24, 0.02, COLOR.b);
	float moss = smoothstep(0.52, 0.78, low * 0.52 + max(up.y, 0.0) * 0.30 + patch * 0.22 + fine * 0.20 - face.height * 0.16);
	if (moss > 0.01) {
		vec2 uv = UV * 1.6;
		Layer green = read_layer(craft_color, craft_relief, uv, MOSS, dFdx(uv), dFdy(uv));
		color = mix(color, vec3(0.120, 0.165, 0.050) * green.color * 2.0, moss * 0.80);
	}
	// The roots sink into the shade of the grass.
	color *= mix(0.62, 1.0, smoothstep(-0.02, 0.10, COLOR.b)) * mix(0.72, 1.0, COLOR.g);

	if (living < 9000.0) {
		float ragged = sin(place.y * 1.3) * 0.5 + (fine - 0.5);
		color = mix(color, essence_ash(color), essence_lost(place.xz, ragged) * 0.92);
		EMISSION = ESSENCE_LIGHT * essence_front(place.xz, ragged) * 0.22;
	}
	ALBEDO = color;
	// Light from the sky and the leaves reaches the trunk below its own crown.
	EMISSION += color * shade_tint * mix(0.25, 0.75, COLOR.g);
	NORMAL = normal;
	ROUGHNESS = 0.90;
	SPECULAR = 0.18;
	AO = mix(0.55, 1.0, COLOR.g) * mix(0.75, 1.0, face.height);
	AO_LIGHT_AFFECT = 0.25;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}

void light() {
	// A round trunk turns into the shade gently.
	float front = max(0.0, (dot(NORMAL, LIGHT) + 0.28) / 1.28);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * front / PI;
}
