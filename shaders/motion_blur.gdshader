shader_type canvas_item;
render_mode unshaded;
// Smears the picture along the way it moves: sideways when the camera turns,
// outwards when the runner rushes on. The runner stays sharp.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
// How far the picture slid since the last frame, in parts of the screen.
uniform vec2 slide = vec2(0.0);
uniform float rush = 0.0;
// Middle and size of the runner on the screen.
uniform vec4 keep = vec4(0.5, 0.6, 0.12, 0.3);

void fragment() {
	vec2 out_way = SCREEN_UV - vec2(0.5, 0.45);
	vec2 step_by = slide + out_way * rush * smoothstep(0.10, 0.62, length(out_way));
	vec2 from_runner = (SCREEN_UV - keep.xy) / max(keep.zw, vec2(0.01));
	step_by *= smoothstep(0.75, 1.35, length(from_runner));
	float jitter = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	vec3 rgb = vec3(0.0);
	float weight = 0.0;
	for (int i = 0; i < 9; i++) {
		float t = (float(i) + jitter) / 8.0 - 0.5;
		vec2 at = SCREEN_UV + step_by * t;
		// Nothing of the runner may leak into the background.
		vec2 gap = (at - keep.xy) / max(keep.zw, vec2(0.01));
		float w = 0.12 + smoothstep(0.55, 1.0, length(gap));
		rgb += textureLod(screen, at, 0.0).rgb * w;
		weight += w;
	}
	COLOR = vec4(rgb / weight, 1.0);
}
