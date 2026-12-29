// Made by tools/arcane_daylight.gd from energy.gdshader in Arcana. Do not edit.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
#include "res://Arcana/Shaders/shared.gdshaderinc"
uniform sampler2D sigils : filter_linear_mipmap,repeat_disable;
uniform bool facing;
uniform float reach;
uniform float light_gain;
uniform float cover=1.;
void vertex(){
	if(facing){
		mat4 b=MODELVIEW_MATRIX;
		MODELVIEW_MATRIX=mat4(vec4(length(b[0].xyz),0.,0.,0.),vec4(0.,length(b[1].xyz),0.,0.),vec4(0.,0.,length(b[2].xyz),0.),b[3]);
	}
}
void fragment(){
	vec2 p=(UV-.5)*2.;
	p.y=-p.y;
	float t=clock;
	float r=length(p);
	float a=atan(p.y,p.x+.00001);
	float u=key*.037+layer_seed;
	vec3 col=vec3(0.);
	float coverage=0.;
	float fade=1.-smoothstep(.76,1.,r);
	vec2 drift=.136*drift_at(1.13);
	vec2 h=field(p*.52+drift+u);
	vec2 q=p+.18*warp*h;
	float n=noise2(q*.76-drift+u);
	float j=noise2(q*1.7+h*.09*swirl+drift.yx);
	float grit=detail>1?turbulence(q*2.53+h*.17,-drift):j;
	float cloud=max(0.,(n*.57+j*.32+grit*.11-.24)*2.12);
	if(kind<=5){
		// Spatial windows, plasma, event horizon and fractured apertures.
		vec2 v=turn(t*.43+r*.62)*p;
		vec2 w=field(v*.51+u+drift*.51);
		float m=noise2(v*.88+w*.27*swirl-drift*.71);
		float fil=abs(noise2(v*1.6+w*.4+drift)-.5);
		float jag=(kind==1 || kind==3)?(.14*sin(3.*a+t)+.1*cos(5.*a-1.6)+.36*(n-.5)):.0;
		float rim=kind==4?.345:.566;
		float d=r-rim+(h.x*.105+(m-.5)*.07)*warp+jag*.51;
		if(kind==3){d=abs(p.x+.12*sin(p.y*6.+t)+.09*h.x)-.24*(1.-p.y*p.y*1.85)+jag*.26;}
		float filaments=band(fil,.034)*(.22+cloud);
		float gas=pow(max(0.,cloud+.26*m),2.)*(.6+swirl*.32);
		float e=band(d,.008)*1.39+band(d,.024)*(.5+2.6*filaments)+band(d,.092)*gas*1.1;
		col=main_tint*(halo*.44*band(d,.185)+.65*gas*band(d,.16));
		col+=edge_tint*(e*.56+.6*filaments*band(d,.18))+hot_tint*(pow(e,1.66)*.37);
		float inside=1.-smoothstep(-.02,.01,d);
		if(kind==2){
			float f=pow(cloud+.18,2.)*(.13+1.5*band(r,.27))+filaments*.56;
			col+=fire(f*.82)*inside+hot_tint*band(r,.079)*1.35+edge_tint*band(r,.17)*halo*.41;
		}else{
			vec2 stars=turn(r*2.-t*.07)*p;
			float dust=texture(flow_map,stars*.39).b;
			float star=pow(max(0.,dust),28.)*4.;
			vec3 void_col=main_tint*(.035+gas*.067)+edge_tint*(filaments*.075+star*.75);
			if(kind==4){void_col*=.009;}
			if(kind==5){void_col+=fire(.32*gas+.08)*.72;}
			col*=1.-inside*smoothstep(.003,.128,-d)*.995;
			col+=inside*void_col;
			coverage=inside;
		}
	}else if(kind==6 || kind==7){
		// The three engraved channels counter-rotate.
		float outer=angle_at(-.57*spin_rate);
		float middle=angle_at(1.45*spin_rate);
		float inner=angle_at(-1.95*spin_rate);
		vec3 rings=vec3(texture(sigils,turn(outer)*p*.5+.5).r,texture(sigils,turn(middle)*p*.5+.5).g,texture(sigils,turn(inner)*p*.5+.5).b);
		float f=dot(rings,vec3(1.,.94,1.15));
		float wave=.78+.22*cos(a*6.-angle_at(2.7)+r*5.);
		float ink=band(r-.735+.053*cos(12.*a+middle),.006);
		float flares=pow(.5+.5*cos(a*8.+outer),26.)*band(r-.91,.083);
		f+=ink*.59+flares*.82;
		if(period<.01) f*=.44+.56*smoothstep(r*.23,r*.23+.19,phase);
		col=fire(f*wave*1.18)+main_tint*halo*(band(r-.905,.057)*.45+band(r-.46,.08)*.21+band(r,.32)*.38);
		if(kind==7){col*=smoothstep(.37,.71,r);}
		fade=1.-smoothstep(.986,1.,r);
	}else if(kind==8 || kind==9){
		float radius=kind==8?(.13+.69*(1.-pow(1.-phase,3.))):.64;
		if(period>.01) radius=.632+.109*sin(phase*TAU*2.);
		float d=r-radius+.088*h.y*warp;
		float f=band(d,.016)*1.05+band(d,.07)*cloud+.42*band(d+.08,.013)*grit;
		float fringe=band(d+.148+.047*h.x,.031)*(.48+.52*cos(a*31.+n*9.));
		f+=.78*fringe;
		col=fire(f)*(.57+.59*n)+main_tint*halo*.24*band(d,.16);
		fade=1.-smoothstep(.87,1.,r);
	}else if(kind==13){
		float cross_a=band(p.x,.011)*band(p.y,.23)+band(p.y,.008)*band(p.x,.35);
		col=hot_tint*cross_a*.93+fire(1.48*band(r,.107))+main_tint*halo*band(r,.27)*.62;
	}else if(kind==14){
		float f=pow(cloud+.26,2.)*band(r-.36,.22)*1.35+band(r,.19);
		col=fire(f)+main_tint*band(r,.45)*.7*halo;
	}else if(kind==15){
		float vein=band(noise2(p*.39+u+h*.056)-.49,.014);
		col=fire(vein*1.31)*smoothstep(.05,.46,cloud)+main_tint*cloud*.16;
	}else if(kind==16){
		vec2 v=turn(r*5.+angle_at(.89*spin_rate))*p;
		float arm=pow(.5+.5*cos(atan(v.y,v.x+.0001)*3.+h.x*4.*warp),4.);
		col=fire((arm*.89+.15)*(.23+cloud)*band(r-.43,.22))+main_tint*.17*halo;
	}else if(kind==17){
		col=main_tint*light_gain*halo*band(r,.39)*.55*(.56+.66*n);
		col+=edge_tint*light_gain*band(r-.43,.085)*.12*cloud;
	}else if(kind==18){
		float d=abs(length(vec2(p.x,p.y*.82))-.59+.07*h.x*warp);
		col=fire(band(d,.025)+cloud*band(d,.138)*1.4)*smoothstep(-.5,.4,p.y);
	}else if(kind==19){
		float l=abs(abs(p.x)-.22);
		float f=band(min(l,abs(abs(p.y)-.22)),.028);
		float cross_mask=max(sat(1.-abs(p.x)*8.),sat(1.-abs(p.y)*8.));
		col=fire(cross_mask)*(.91+.14*grit)+main_tint*halo*band(r,.29)*.52;
		col+=edge_tint*band(r-.47,.012)*(.56+.42*cos(a*4.+angle_at(1.53)));
		fade*=1.-smoothstep(.49,.58,r);
	}
	col=radiance(col*fade);
#ifdef DARK_WINDOW
	float alpha=max(coverage,sat(max(col.r,max(col.g,col.b))*2.8));
	ALBEDO=col/max(alpha,.001)*min(1.5,power);
	ALPHA=sat(alpha*power);
#else
	ALBEDO=col;
	ALPHA=sat(power)*smoothstep(0.,.043,max(col.r,max(col.g,col.b)));
	ALBEDO*=max(1.,power);
#endif
	// Light covers what is behind it.
	ALBEDO*=ALPHA;
	ALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
}
