shader_type spatial;
#include "res://shaders/essence_land.gdshaderinc"
#include "res://shaders/surface.gdshaderinc"
#include "res://shaders/air.gdshaderinc"
// Pieces of an island that is coming apart. They hang in the air and drift
// further out as the well loses its strength.

uniform sampler2DArray land_color : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2DArray land_relief : filter_linear_mipmap, repeat_enable;
uniform float drift = 0.0;
varying vec3 place;
varying vec3 body;
varying vec3 facing;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 out_way = normalize(origin.xz - well);
	float beat = TIME * 0.55 + origin.x * 0.7 + origin.z * 0.4;
	vec3 shift = vec3(out_way.x, 0.0, out_way.y) * drift * 4.2 + vec3(0.0, sin(beat) * 0.35 + drift * 1.1 - 0.6, 0.0);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz + shift;
	place = world;
	body = VERTEX * length(MODEL_MATRIX[0].xyz) + origin * 0.31;
	facing = NORMAL;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
}

void fragment() {
	vec3 share = abs(facing);
	vec2 uv = (share.y > max(share.x, share.z) ? body.xz : (share.x > share.z ? body.zy : body.xy)) / 2.6;
	vec2 dx = max(abs(dFdx(body.xz)), abs(dFdx(body.zy))) / 2.6;
	vec2 dy = max(abs(dFdy(body.xz)), abs(dFdy(body.zy))) / 2.6;
	Layer rock = read_layer(land_color, land_relief, uv, 3.0, dx, dy);
	vec3 color = COLOR.rgb * rock.color * 3.4;
	float lost = essence_lost(place.xz, 0.0);
	ALBEDO = mix(color, essence_ash(color), lost);
	float seam = abs(sin(place.x * 2.3 + sin(place.y * 3.1)) * cos(place.z * 2.1 - place.y));
	EMISSION = NULL_LIGHT * (1.0 - smoothstep(0.0, 0.055, seam)) * lost * 1.1;
	NORMAL = bump(NORMAL, VERTEX, uv, rock.slope * 0.8);
	AO = mix(0.5, 1.0, smoothstep(0.05, 0.6, rock.height));
	AO_LIGHT_AFFECT = 0.3;
	ROUGHNESS = rock.rough;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
