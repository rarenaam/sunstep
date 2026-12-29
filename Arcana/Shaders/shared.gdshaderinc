uniform vec3 main_tint : source_color;
uniform vec3 edge_tint : source_color;
uniform vec3 hot_tint : source_color;
uniform float clock;
uniform float phase;
uniform float power;
uniform float halo;
uniform float warp;
uniform float swirl;
uniform float key;
uniform int kind;
uniform int detail;
uniform sampler2D flow_map : repeat_enable, filter_linear_mipmap;
float noise2(vec2 uv){return texture(flow_map,uv).r;}
vec2 field(vec2 uv){return texture(flow_map,uv).rg-.5;}
mat2 turn(float a){float s=sin(a),c=cos(a);return mat2(vec2(c,s),vec2(-s,c));}
float sat(float v){return clamp(v,0.,1.);}
float band(float x,float w){return exp(-abs(x)/max(.0001,w));}
vec3 fire(float x){
	return main_tint*(x*.87)+edge_tint*(x*x*.6)+hot_tint*(x*x*x*.53);
}
// Quantise winding counts only for sustained loops. Negative frequencies retain direction.
uniform float period=0.;
uniform float spin_rate=1.;
uniform int family=0;
uniform float layer_seed=0.;
uniform float accent_pulse=0.;
float angle_at(float radians_per_second){
	if(period<.01 || radians_per_second==0.) return clock*radians_per_second;
	float cycles=radians_per_second*period/TAU;
	return clock*TAU/period*sign(cycles)*max(1.,floor(abs(cycles)+.5));
}
vec2 drift_at(float speed){
	float a=angle_at(speed);
	return vec2(cos(a),sin(a));
}
vec2 advect(vec2 st,float speed){
	// Both axes of flow_map repeat. Integer travel wraps without a jump.
	float dist=period<.01?clock*speed:clock*round(speed*period)/period;
	return st-vec2(0.,dist);
}
float turbulence(vec2 p, vec2 drift){
	float h=noise2(p+drift);
	if(detail>0) h=.69*h+.31*noise2(turn(.73)*p*2.07-drift);
	if(detail>1) h=.81*h+.19*noise2(turn(-.36)*p*4.31+drift.yx);
	if(detail>2) h=.91*h+.09*noise2(p*8.27-drift.yx);
	return h;
}
vec3 radiance(vec3 c){
	c=max(c,vec3(0.));
	return c/(1.+.32*max(0.,max(c.r,max(c.b,c.g))-.6));
}
