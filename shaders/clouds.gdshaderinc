// Light on a cloud, for every shader that draws one. Needs air.gdshaderinc.

// `facing` is how much a billow turns to the sun, from -1 to 1, `open_` how
// little lies around it, `side` how much the eye looks towards the sun.
vec3 cloud_light(float facing, float open_, float lit_share, float side) {
	// Thick cloud passes light on, so the shade starts late and ends softly.
	float light = smoothstep(-0.45, 1.02, facing) * mix(0.48, 1.0, lit_share);
	light = clamp(light * mix(0.55, 1.08, open_), 0.0, 1.0);
	vec3 deep = mix(cloud_dark * 0.86, middle_tint * 0.80, 0.40);
	vec3 shade = mix(cloud_dark * 1.10, haze_tint, 0.26);
	vec3 lit = mix(cloud_tint * (0.90 + 0.16 * side), glow_tint, side * side * 0.30);
	lit = mix(lit, vec3(dot(lit, vec3(0.38, 0.42, 0.20))) * vec3(1.04, 1.0, 1.0), 0.22);
	vec3 rgb = mix(deep, shade, smoothstep(0.05, 0.55, open_ * 0.6 + light * 0.6));
	return mix(rgb, lit, light * light * (3.0 - 2.0 * light));
}
