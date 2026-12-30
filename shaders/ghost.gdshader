shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, shadows_disabled, fog_disabled;
// Somebody who is only remembered: light along the edges, hardly anything in
// the middle, and gone towards the feet. The world behind is painted on instead
// of blended in, so nobody shows their insides. COLOR is linear.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec3 tone : source_color = vec3(0.45, 0.76, 1.0);
uniform float presence : hint_range(0.0, 1.0) = 1.0;
// Height above the origin of the model where it is complete.
uniform float solid_from = 0.75;
varying vec3 tint;
varying float up;

void vertex() {
	tint = COLOR.rgb;
	up = VERTEX.y;
}

void fragment() {
	vec3 behind = textureLod(screen, SCREEN_UV + NORMAL.xy * vec2(1.0, -1.0) * 0.012, 0.0).rgb;
	float edge = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.1);
	float shape = sqrt(clamp(dot(tint, vec3(0.3, 0.55, 0.15)), 0.0, 1.0));
	float drift = 0.90 + 0.10 * sin(up * 26.0 - TIME * 2.6);
	float feet = smoothstep(-0.10, solid_from, up);
	vec3 light = tone * (0.20 + 0.62 * shape + 1.15 * edge) * drift;
	ALBEDO = mix(behind, behind * 0.45 + light, clamp((0.42 + 0.30 * shape + 0.5 * edge) * feet, 0.0, 1.0) * presence);
}
