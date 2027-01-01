// The picture of the water, for both brook shaders.
void fragment() {
	vec2 at = place.xz;
	vec3 eye = CAMERA_POSITION_WORLD - place;
	float away = length(eye);
	eye /= max(away, 0.001);
	bool below = eye.y < 0.0;
	vec2 flow = UV2;
	vec4 a = carried(at, flow, 5.6, 0.30);
	vec4 b = carried(at + 1.7, flow * 1.35, 2.5, 0.43);
	float calm = COLOR.a * smoothstep(0.02, 0.7, UV.x);
	vec2 slope = (a.rg * 2.0 - 1.0) * 0.13 + (b.rg * 2.0 - 1.0) * 0.075;
	slope += swell(at).xy * 0.016 * calm;
	slope *= 1.0 + COLOR.g * 1.6;
	vec3 stirred = ring_count > 0 ? ring_waves(at) : vec3(0.0);
	slope += stirred.xy * 0.55;
	// Far away all of it melts into a smooth shine.
	slope *= 1.0 / (1.0 + away * 0.018);
	slope *= 1.0 - dry;
	float height = a.b * 0.55 + b.b * 0.45;
	float lace = a.a * 0.55 + b.a * 0.45;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));

	float deep = UV.x;
	float through = deep / max(abs(eye.y), 0.12);
	float tall = deep;
	vec3 bed = vec3(0.0);
	float shown = 0.0;
#ifdef CLEAR_WATER
	shown = 1.0;
	vec2 uv = SCREEN_UV;
	mat4 from_screen = INV_PROJECTION_MATRIX;
	float here = -VERTEX.z;
	vec3 straight = seen_at(uv, from_screen);
	vec3 deepest = (INV_VIEW_MATRIX * vec4(straight, 1.0)).xyz;
	tall = mix(deep, below ? 1.0 : place.y - deepest.y, COLOR.a);
	vec2 bend = (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy * vec2(1.0, 1.0);
	float give = clamp(-straight.z - here, 0.0, 1.6) / (1.0 + here * 0.55);
	vec2 bent = clamp(uv + bend * give * 0.30, vec2(0.002), vec2(0.998));
	vec3 farther = seen_at(bent, from_screen);
	if (-farther.z < here) {
		bent = uv;
		farther = straight;
	}
	through = mix(through, max(0.0, length(farther) - length(VERTEX)), COLOR.a);
	bed = textureLod(screen, bent, 0.0).rgb;
#endif

	float glance = clamp(dot(normal, below ? -eye : eye), 0.0, 1.0);
	float facing = clamp(dot(normal, sun_way), 0.0, 1.0);
	vec3 murk = mix(shore_tint, deep_tint, smoothstep(0.1, 1.7, tall)) * (0.84 + 0.32 * height);

	// Foam: a band that breathes along the bank and around what stands in the
	// water, more of it where the water is churned, and where somebody splashes.
	float breath = 0.055 * sin(TIME * 0.9 + soft_grain(at * 0.5) * 9.0);
	// Somebody who swims just below the surface does not turn white.
	float bank = 1.0 - smoothstep(0.35, 1.0, UV.x);
	float shore = (1.0 - smoothstep(0.0, mix(0.09, 0.20 + breath, bank), tall)) * mix(0.72, 1.0, bank);
	float second = smoothstep(0.17, 0.25, tall + breath) * (1.0 - smoothstep(0.25, 0.40, tall + breath)) * 0.55;
	float foam = smoothstep(0.50, 0.95, lace * 0.75 + height * 0.25 + shore * 0.42) * smoothstep(0.0, 0.4, shore) * COLOR.a;
	foam += smoothstep(0.30, 0.62, lace) * second * bank * COLOR.a;
	foam += smoothstep(1.0 - COLOR.g * 0.95, 1.25 - COLOR.g * 0.85, lace * 0.75 + height * 0.45) * COLOR.g;
	foam += smoothstep(0.55, 0.95, lace * 0.55 + height * 0.25 + stirred.z * 0.75) * min(stirred.z * 1.5, 1.0);
	foam += smoothstep(0.80, 0.95, lace) * 0.14 * length(flow);
	foam = clamp(foam, 0.0, 1.0) * (1.0 - dry);

	vec3 back = reflect(-eye, normal);
	back.y = abs(back.y);
	float fresnel = 0.025 + 0.975 * pow(1.0 - glance, 5.0);
	vec3 mirror = air_sky(back) * 0.92;
#ifdef CLEAR_WATER
	if (mirror_steps > 0 && !below && away < 45.0) {
		// Walk along the mirrored look until something is in the way.
		vec3 ray = (VIEW_MATRIX * vec4(back, 0.0)).xyz;
		float stride = 0.35 + away * 0.02;
		float run = stride * (0.5 + grain(FRAGCOORD.xy * 0.37));
		for (int i = 0; i < mirror_steps; i++) {
			vec3 spot = VERTEX + ray * run;
			vec4 flat_spot = PROJECTION_MATRIX * vec4(spot, 1.0);
			vec2 look = flat_spot.xy / flat_spot.w * 0.5 + 0.5;
			if (flat_spot.w <= 0.0 || look.x < 0.0 || look.x > 1.0 || look.y > 1.0 || look.y < 0.0) {
				break;
			}
			float gap = -spot.z + seen_at(look, INV_PROJECTION_MATRIX).z;
			if (gap > 0.0 && gap < stride * 2.2 + 0.3) {
				float rim = smoothstep(0.0, 0.12, look.x) * smoothstep(1.0, 0.88, look.x) * smoothstep(1.0, 0.86, look.y);
				mirror = mix(mirror, textureLod(screen, look, 0.0).rgb, rim);
				break;
			}
			run += stride;
			stride *= 1.24;
		}
	}
#endif

	vec3 glow;
	float cover = 1.0;
	if (below) {
		// Straight up you look out of the water. Further away it is a mirror.
		vec3 up = -eye;
		float window = smoothstep(0.50, 0.78, up.y + (height - 0.5) * 0.34 + slope.x * 0.5);
		vec3 outside = air_sky(normalize(vec3(up.x + slope.x, max(up.y * 0.8, 0.1), up.z + slope.y)));
#ifdef CLEAR_WATER
		outside = mix(outside, textureLod(screen, clamp(SCREEN_UV + slope * 0.12, vec2(0.002), vec2(0.998)), 0.0).rgb, 0.85);
#endif
		vec3 roof = air_murk(0.6) * (0.85 + 0.9 * height);
		glow = mix(roof, outside * vec3(0.72, 0.96, 1.0), window);
		glow += (sun_tint * 0.35 + shade_tint * 0.2) * smoothstep(0.52, 0.85, lace) * 0.55;
		glow = mix(glow, water_light(0.8) * 0.75, foam * 0.7);
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
	} else {
		vec3 clear = exp(-through * swallow);
		float cloudy = 1.0 - exp(-through * 0.50);
		glow = bed * clear * (1.0 - fresnel) * (1.0 - foam * 0.85) * shown;
		glow += mirror * fresnel * (1.0 - foam);
		ALBEDO = mix(murk * cloudy * 0.62, vec3(0.80, 0.87, 0.90), foam * 0.88);
		cover = mix(clamp(cloudy + 0.15 + fresnel + foam, 0.0, 1.0), 1.0, shown);
		ROUGHNESS = mix(0.09, 0.75, foam);
		SPECULAR = 0.42 * (1.0 - foam);
	}
	// Without its well the stream leaves a dull bed behind.
	ALBEDO = mix(ALBEDO, vec3(0.075, 0.062, 0.105), dry);
	ROUGHNESS = mix(ROUGHNESS, 0.95, dry);
	SPECULAR *= 1.0 - dry;
	EMISSION = glow * (1.0 - dry);
	NORMAL = normalize((VIEW_MATRIX * vec4(below ? -normal : normal, 0.0)).xyz);
	ALPHA = mix(cover, 1.0, dry) * COLOR.r;
	FOG = air_haze(place, CAMERA_POSITION_WORLD);
}
