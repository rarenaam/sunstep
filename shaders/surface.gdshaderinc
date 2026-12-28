// Reading the texture layers. Color holds the height of the relief in alpha.
// Relief holds a normal in RG and the roughness in B.

struct Layer {
	vec3 color;
	float height;
	vec2 slope;
	float rough;
};

Layer read_layer(sampler2DArray colors, sampler2DArray reliefs, vec2 uv, float index, vec2 dx, vec2 dy) {
	vec4 a = textureGrad(colors, vec3(uv, index), dx, dy);
	vec3 b = textureGrad(reliefs, vec3(uv, index), dx, dy).rgb;
	return Layer(a.rgb, a.a, b.rg * 2.0 - 1.0, b.b);
}

// Lays one layer over another. The high parts of both win along the seam, so
// stones stick out of the soil and soil gathers in the gaps.
Layer cover_layer(Layer under, Layer over, float amount, float sharp) {
	float bias = (over.height - under.height) * (1.0 - abs(amount * 2.0 - 1.0));
	float t = smoothstep(0.5 - sharp, 0.5 + sharp, amount + bias * 0.9);
	return Layer(mix(under.color, over.color, t), mix(under.height, over.height, t),
		mix(under.slope, over.slope, t), mix(under.rough, over.rough, t));
}

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

float soft_grain(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(vec2(0.0), vec2(1.0), fract(at));
	return mix(mix(grain(cell), grain(cell + vec2(1.0, 0.0)), part.x),
		mix(grain(cell + vec2(0.0, 1.0)), grain(cell + vec2(1.0)), part.x), part.y);
}

// A normal from a texture on a mesh without tangents. Everything in view space.
vec3 bump(vec3 normal, vec3 place, vec2 uv, vec2 slope) {
	vec3 px = dFdx(place);
	vec3 py = dFdy(place);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	float turn = sign(dot(cross(px, py), normal));
	vec3 a = cross(py, normal) * turn;
	vec3 b = cross(normal, px) * turn;
	vec3 along = a * ux.x + b * uy.x;
	vec3 down = a * ux.y + b * uy.y;
	float size = inversesqrt(max(max(dot(along, along), dot(down, down)), 1e-12));
	float lift = sqrt(max(1.0 - dot(slope, slope), 0.05));
	return normalize(normal * lift + (along * slope.x - down * slope.y) * size);
}
