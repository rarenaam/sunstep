// Made by tools/arcane_daylight.gd from volume.gdshader in Arcana. Do not edit.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
#include "res://Arcana/Shaders/shared.gdshaderinc"
varying vec3 rest_pos;
varying float shell;
uniform float cover=1.;
void vertex(){
	shell=floor(COLOR.r*12.+.5);
	rest_pos=VERTEX;
	float f=UV.y;
	float k=layer_seed+shell*4.2;
	float beat=angle_at(3.1);
	vec2 wave=vec2(sin(f*9.-beat+k),cos(f*11.-angle_at(4.2)+k));
	if(kind==10){
		vec2 wind=vec2(.6*sin(beat+k),.46*cos(beat+k));
		VERTEX.xz+=f*(.14*wave*swirl+wind*f*.41)*warp;
		VERTEX.y+=f*f*(.16*cos(angle_at(6.1)+k)+.093*sin(VERTEX.x*13.+beat))*swirl;
	}else if(kind==12){
		VERTEX.xz+=wave*swirl*.075*sin(PI*f);
	}else if(kind==11){
		VERTEX.xz+=wave*.083*warp;
		VERTEX.y+=sin(7.*VERTEX.x+angle_at(1.75)+k)*.079*swirl;
	}else if(kind==3){
		VERTEX.xz+=.066*wave*warp;
	}else{
		vec3 p=VERTEX;
		float t=angle_at(2.4);
		float w=sin(p.x*11.+t)*sin(p.y*8.-t+k)*cos(p.z*14.-t);
		VERTEX+=NORMAL*(kind==4?.008:.047)*w*swirl;
	}
}
void fragment(){
	vec3 p=rest_pos;
	float f=UV.y;
	float u=key*.013+layer_seed;
	float view_dot=abs(dot(normalize(NORMAL),VIEW));
	float rim=1.-view_dot;
	vec3 c=vec3(0.);
	float alpha=1.;
	vec2 spin=drift_at(1.27);
	vec2 st=vec2(p.x+.53*p.z,p.y-.38*p.z)+u+shell*.367;
	vec2 h=field(st*.49+spin*.136);
	vec2 q=st+.28*warp*h;
	float n=turbulence(q*.69,.18*spin);
	float curl=noise2(q*1.36-.21*spin.yx+.17*swirl*h);
	float vein=band(curl-.51,.034);
	float hot=pow(sat((n-.29)*2.8),2.);
	if(kind==10){
		// Rising sheets of combustion wrapped around separate curling volumes.
		vec2 uv=advect(vec2(1.32*p.x+.76*p.z,f*.91),.54)+u+shell*.23;
		vec2 wind=field(uv+.12*spin);
		vec2 burn=uv+wind*.35*warp;
		float fuel=noise2(burn+spin*.056);
		if(detail>0) fuel=.71*fuel+.29*noise2(burn*2.-spin*.069);
		if(detail>1) fuel=.84*fuel+.16*noise2(burn*4.+spin*.088);
		float smoke_edge=(fuel-.5)*2.45+(curl-.53)*.92;
		float body=sat(.87-f*1.1+smoke_edge+.14*vein);
		body*=.38+.62*smoothstep(.15,.55,body);
		float edge=band(body-.32,.105);
		float base=smoothstep(.0,.13,f)*(1.-smoothstep(.72,1.,f));
		c=main_tint*(body+.21*halo*edge)+edge_tint*(body*body*.71+vein*.37*body);
		c+=hot_tint*pow(body,5.)*.46;
		alpha=base*(shell<.5?.84:.365)*(.11+.89*view_dot)*(.53+.47*body);
	}else if(kind==11){
		// A soft rim on both sides of each displaced mist lobe suppresses hard contours.
		c=mix(main_tint,edge_tint,n*.64)*(.14+.96*hot+.18*curl);
		alpha=pow(view_dot,1.52)*(.18+.41*hot)*(shell<.5?.9:.55);
	}else if(kind==12){
		float current=noise2(advect(vec2(p.x+p.z,f*1.8),.98)+h*.14);
		float stripe=band(current-.5,.067);
		c=mix(main_tint,edge_tint,n)*(.24+.44*hot)+hot_tint*(.34*stripe+.16*rim);
		alpha=smoothstep(0.,.16,f)*smoothstep(0.,.16,1.-f)*(shell<.5?.97:.087+.28*stripe)*smoothstep(.0,.6,view_dot)*(.42+.74*current);
	}else if(kind==4){
		// Dark event horizon. The curved lens keeps its silhouette when orbiting.
		float edge=pow(rim,2.1);
		c=main_tint*(.008+edge*(1.9+halo*.6))+edge_tint*(edge*hot+pow(rim,6.))+hot_tint*pow(rim,9.);
	}else if(kind==3){
		c=main_tint*(.044+.27*hot+halo*rim*rim)+edge_tint*(rim*rim+.52*vein)+hot_tint*(vein*rim);
		alpha=smoothstep(0.,.105,f)*smoothstep(0.,.105,1.-f);
	}else{
		float plasma=band(n-.53+.09*(curl-.5),.016);
		float edge=pow(rim,1.55);
		float b=.026+.29*hot+.57*plasma;
		float thread=band(n-.47+.17*(curl-.59),.022);
		c=main_tint*(b+edge*halo*.91)+edge_tint*(.48*vein+.22*edge+.27*hot);
		c+=mix(main_tint,edge_tint,.54)*thread*(.27+.68*hot);
		c+=hot_tint*(.35*vein*plasma+.45*edge*hot+.15*accent_pulse);
		if(kind==14){
			c*=.32+hot+.41*vein;
			c+=main_tint*halo*edge*.41;
		}
		alpha=(shell<.5?.61:(shell<1.5?.34:.24))*smoothstep(.0,.56,view_dot)*(.55+.55*hot+.3*vein);
		if(family==0) alpha*=1.24;
	}
#ifdef OCCULT
	ALBEDO=radiance(c*min(power,1.6));
	ALPHA=sat(power*alpha);
#else
	ALBEDO=radiance(c*power);
	ALPHA=sat(alpha);
#endif
	// Light covers what is behind it.
	ALBEDO*=ALPHA;
	ALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
}
