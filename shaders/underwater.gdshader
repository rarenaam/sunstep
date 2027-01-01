shader_type canvas_item;
render_mode unshaded;
// The picture of somebody below the surface: it sways, and light comes down in
// soft beams from above.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float sway = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 bend = vec2(sin(uv.y * 17.0 + TIME * 1.5) + sin(uv.y * 7.0 - TIME * 1.1), cos(uv.x * 13.0 + TIME * 1.3)) * 0.0016 * sway;
	vec3 rgb = textureLod(screen, clamp(uv + bend, vec2(0.001), vec2(0.999)), 0.0).rgb;
	rgb *= vec3(0.72, 0.93, 0.98);
	vec2 middle = uv - 0.5;
	float beam = sin((uv.x + uv.y * 0.22) * 21.0 + TIME * 0.32) * sin((uv.x + uv.y * 0.22) * 8.7 - TIME * 0.21);
	float from_above = smoothstep(0.85, 0.0, uv.y);
	rgb += vec3(0.30, 0.70, 0.72) * max(beam, 0.0) * from_above * 0.075;
	rgb *= mix(vec3(1.0), vec3(0.66, 0.86, 0.92), smoothstep(0.30, 0.78, length(middle)));
	COLOR = vec4(rgb, 1.0);
}
