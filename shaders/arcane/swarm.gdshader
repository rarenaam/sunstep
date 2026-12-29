// Made by tools/arcane_daylight.gd from swarm.gdshader in Arcana. Do not edit.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_premul_alpha, shadows_disabled;
#include "res://Arcana/Shaders/shared.gdshaderinc"
uniform float rate;
uniform float span;
uniform float gravity;
uniform float size_gain;
uniform float streak;
uniform float radius;
varying vec3 tint;
varying float strength;
uniform float cover=1.;
void vertex(){
	vec4 k=INSTANCE_CUSTOM;
	float id=float(INSTANCE_ID);
	float t=angle_at(rate*1.1);
	float cycles=rate*(.4+k.b*.38)/span;
	float life=clock*cycles;
	if(period>.01){
		float count=period*cycles;
		life=phase*round(count)+(count-round(count))*sin(phase*TAU)/TAU;
	}
	float f=fract(k.r+life);
	float a=k.g*TAU;
	float y=k.b*2.-1.;
	float d=sqrt(max(0.,1.-y*y));
	vec3 normal=vec3(cos(a)*d,y,sin(a)*d);
	float rad=(.16+.84*sqrt(k.a));
	float sz=(.013+.027*pow(k.a,3.))*size_gain;
	float stretch=1.;
	float rot=0.;
	float glow=sin(PI*f);
	vec3 pos=normal*rad;
	if(kind==0){a+=f*1.26+sin(t+k.a*9.)*.17;pos=vec3(cos(a)*rad*.79,f*1.61,sin(a)*rad*.79);stretch=1.86+k.r*2.35;rot=sin(a+t)*.36;}
	if(kind==1){pos=normal*(.42+.69*f);stretch=1.4;rot=atan(normal.y,normal.x+.00001)-PI*.5;}
	if(kind==2){pos=normal*((.17+1.1*(1.-pow(1.-phase,3.)))*rad);pos.y+=phase*(.72-1.11*phase);glow=1.-phase*.87;stretch=2.35;rot=atan(normal.y,normal.x+.00001)-PI*.5;}
	if(kind==3){a+=t;pos=vec3(cos(a)*rad,(f-.5)*.49,sin(a)*rad);sz*=1.62;}
	if(kind==4){pos=normal*(1.24-f*1.19);pos.xz=turn(f*3.9)*pos.xz;stretch=2.+f*3.;rot=a+f*3.9;}
	if(kind==5){a+=t*2.+f*3.;pos=vec3(cos(a)*rad*(1.2-.84*f),f*1.81,sin(a)*rad*(1.2-.84*f));}
	if(kind==6 || kind==7){
		pos=kind==6?vec3(2.*k.g-1.,1.-f,k.b*2.-1.)*1.58:vec3(cos(a)*rad*.82,f*1.46,sin(a)*rad*.82);
		stretch=7.+6.*k.a;
		sz*=.57;
	}
	if(kind==8){
		vec3 drift=vec3(sin(t+k.a*34.),cos(t+17.*k.g),sin(t*2.+21.*k.b));
		pos=vec3((k.g-.5)*1.76,.38+.39*k.r,k.b*1.75-.875)+drift*vec3(.18,.31,.16);
		glow=.21+.84*pow(.5+.5*sin(t*(2.+floor(k.a*3.))+k.g*52.),2.);
		sz*=3.1;
	}
	if(kind==9){pos=vec3(-f*streak*1.86,y*.26*f,(k.a-.5)*.51*f)*1.3;stretch=3.;rot=1.57;}
	if(kind==10){a+=t;pos=vec3(cos(a)*(.72+f*.42),sin(a)*(.72+f*.42),y*.36*f);stretch=1.56;rot=a-PI*.5;}
	if(kind==11){pos=vec3(f*2.-1.,.12*sin(f*6.+a),.14*cos(f*6.+a));stretch=2.8;rot=1.57;}
	if(kind==12){pos=vec3((k.g-.5)*1.9,1.-f,k.b*1.9-.94);sz*=1.68;rot=t+a;stretch=1.48;}
	if(kind==13){pos=vec3(k.g*2.-1.,k.b*1.21+.068*cos(t+a),.74*sin(2.*a));sz*=1.7;stretch=2.35;rot=.07;}
	if(kind==14){pos=vec3(cos(a)*rad*f,.1+sin(f*3.14)*.46,sin(a)*rad*f);stretch=3.;rot=a-PI*.5;}
	if(kind==15){pos=vec3(k.r*2.-1.,.66*(k.r*k.r)+.16*y,.32*(k.g-.5));pos.y+=sin(t+7.*k.a)*.1;rot=1.9;stretch=2.5;}
	if(kind==16){pos=vec3((k.g-.5)*.4,1.-f,.12*y);stretch=5.;}
	if(kind==2){rot+=.39*sin(a*12.);sz*=1.33;stretch+=1.17*k.r;}
	if(kind==8 || kind==13 || kind==15){pos.y-=gravity*.12*sin(t+k.g*9.);}
	else{pos.y-=gravity*f*f*.17;}
	// Three cyclic, cross-coupled eddies add depth without simulation history.
	if(detail>0){
		vec3 p=pos*4.+vec3(t,-t,t*2.);
		vec3 flow=vec3(cos(p.y)-sin(p.z),cos(p.z)-sin(p.x),cos(p.x)-sin(p.y));
		pos+=flow*swirl*(kind==8?.083:.034);
	}
	pos+=swirl*.043*vec3(sin(4.*t+a*16.),cos(2.*t+id),sin(3.*t+a*12.));
	if(kind==6 || kind==7 || kind==16 || kind==9 || kind==11 || kind==1 || kind==2){
		vec3 axis=kind==6 || kind==7 || kind==16?vec3(.07,1.,0.):(kind==1 || kind==2?normal:vec3(1.,0.,0.));
		vec3 local_dir=normalize(mat3(MODELVIEW_MATRIX)*axis);
		rot=atan(local_dir.y,local_dir.x+.00001)-PI*.5;
		stretch=mix(1.,stretch,length(local_dir.xy));
	}
	pos*=radius;
	vec4 world=MODELVIEW_MATRIX*vec4(pos,1.);
	world.xy+=turn(rot)*vec2(VERTEX.x,VERTEX.y*stretch)*sz*length(MODEL_MATRIX[0].xyz);
	POSITION=PROJECTION_MATRIX*world;
	strength=glow*(.59+.47*k.a);
	tint=mix(main_tint,edge_tint,k.g);
}
void fragment(){
	vec2 v=abs(UV*2.-1.);
	float r=length(v);
	float core=band(r,.27);
	float line=band(v.x,.066)*band(v.y,.49)+band(v.y,.056)*band(v.x,.45);
	float spec=core*1.61+line*.33;
	float aura=halo*band(r,.44);
	if(kind==8){
		spec=band(r,.117)*2.9+line*.28;
		aura*=1.39;
	}else if(kind==6 || kind==7 || kind==16){
		spec=band(v.x,.32)*band(v.y,.48)*1.43;
	}else if(kind==12){
		spec=.72*core+1.32*line;
	}
	vec3 c=hot_tint*spec+tint*(core+aura*.8);
	ALBEDO=radiance(c*power*strength);
	ALPHA=(1.-smoothstep(.46,1.,r));
	// Light covers what is behind it.
	ALBEDO*=ALPHA;
	ALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
}
