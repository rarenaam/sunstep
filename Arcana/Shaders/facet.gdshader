shader_type spatial;
render_mode cull_disabled,depth_prepass_alpha,shadows_disabled;
#include "res://Arcana/Shaders/shared.gdshaderinc"
varying vec3 local_p;
void vertex(){
	local_p=VERTEX;
	float t=angle_at(2.4);
	if(kind==1 || kind==2){
		VERTEX+=NORMAL*.018*sin(VERTEX.y*9.+t+2.*VERTEX.x)*warp;
	}else if(kind==4){
		// Different timings per prism. The base stays seated during growth.
		float start=COLOR.r*.21;
		float grow=period>.01?1.:smoothstep(start,start+.49,phase+.085);
		VERTEX.y*=.09+.91*grow;
		VERTEX.xz=mix(UV2,VERTEX.xz,.51+.49*grow);
	}else if(kind==5){
		VERTEX.y+=.084*sin(t+COLOR.g*6.28);
		VERTEX.xz=turn(.08*sin(t+COLOR.r*6.28))*VERTEX.xz;
	}else if(kind==6){
		VERTEX.y+=phase*(COLOR.r-.5)*.81;
		VERTEX.xz=turn(phase*(COLOR.g-.5)*1.4)*VERTEX.xz;
	}
}
void fragment(){
	vec3 normal=normalize(NORMAL);
	float rim=pow(1.-abs(dot(normal,VIEW)),2.1);
	vec2 wind=drift_at(1.34);
	vec2 uv=UV+local_p.z*vec2(.34,.58);
	float n=turbulence(uv*.94,wind*.069);
	vec2 distortion=field(uv*.8+wind*.18);
	float fissure=band(noise2(uv*1.31+distortion*.13)-.53,.014);
	vec3 c=mix(main_tint,edge_tint,sat(.25+.35*local_p.y+.19*COLOR.g));
	vec3 glow=vec3(0.);
	float op=.956;
	float rough=.15+.21*n;
	if(kind==1 || kind==2){
		vec2 tile=UV*vec2(20.,kind==2?5.:9.);
		vec2 cell=tile*vec2(1.,1.73205);
		vec2 a=mod(cell,vec2(1.,1.73205))-.5*vec2(1.,1.73205);
		vec2 b=mod(cell+.5*vec2(1.,1.73205),vec2(1.,1.73205))-.5*vec2(1.,1.73205);
		vec2 hex=abs(dot(a,a)<dot(b,b)?a:b);
		float sd=.5-max(hex.x,dot(hex,vec2(.5,.866025)));
		float seam=1.-smoothstep(.0,.022+min(.12,fwidth(sd)),sd);
		float wave=band(length(local_p-vec3(.31,.17,.96))-(.12+phase*2.1),.072);
		if(period>.01) wave=pow(.5+.5*cos(local_p.y*6.-angle_at(2.2)),8.);
		glow=c*(.23+(.49+wave)*seam+.67*rim+.42*wave)+edge_tint*(rim+.25*fissure)+hot_tint*(wave*seam*.51);
		op=.087+.71*rim+.23*seam+.24*wave+.15*fissure;
		rough=.08;
	}else if(kind==3 || kind==5){
		float lava=smoothstep(.35,.68,n)*fissure;
		glow=c*(.17+.84*lava)+edge_tint*(.48*lava+.32*rim);
		c=mix(c,vec3(.14,.125,.18),.86);
		rough=.63+.29*n;
	}else{
		float glint=pow(sat(dot(normal,normalize(vec3(wind,.95)))),11.);
		float core=pow(sat(.9-length(local_p.xz)*.95),3.);
		float striae=band(fract((uv.y+.22*uv.x+.081*distortion.x)*8.)-.49,.057);
		glow=c*(.22+.33*n+.32*core+.28*fissure);
		glow+=edge_tint*(.41*rim+.18*striae+.22*smoothstep(.25,1.3,local_p.y));
		glow+=hot_tint*(.32*rim+.49*glint+.24*fissure+.065*accent_pulse);
	}
	ALBEDO=c*(.36+.27*n);
	ROUGHNESS=rough;
	METALLIC=.19;
	EMISSION=radiance(glow*power);
	ALPHA=sat(op*power);
}
