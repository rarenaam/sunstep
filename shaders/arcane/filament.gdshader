// Made by tools/arcane_daylight.gd from filament.gdshader in Arcana. Do not edit.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_premul_alpha;
#include "res://Arcana/Shaders/shared.gdshaderinc"
uniform float streak;
varying float flicker;
varying float height;
uniform float cover=1.;
void vertex(){
	float f=UV.x;
	float k=key*.013+layer_seed;
	float a=angle_at(3.34);
	flicker=1.;
	height=VERTEX.y;
	if(kind==1 || kind==7){
		// Spatial displacement keeps all daughter arcs attached to their parents.
		float tick=floor(clock*15.);
		if(period>.01){
			float last_tick=round(period*15.);
			tick=floor(phase*last_tick+.5);
			if(tick>=last_tick) tick=0.;
		}
		float seed=tick*51.17+k;
		vec3 p=vec3(UV2,(COLOR.a-.5)*4.)*vec3(11.,9.,13.);
		vec3 n=sin(p.yzx+seed+cos(p.zxy*1.23+seed*.61));
		if(kind==7) n.y=0.;
		VERTEX+=n*swirl*(kind==7?.014:.046);
		flicker=.63+.46*fract(sin(seed*8.14+floor(COLOR.g*4.))*481.6);
	}else if(kind==2){
		VERTEX.yz+=vec2(sin(a+f*7.+k),cos(a*2.+f*5.))*.077*swirl*(1.-f);
	}else if(kind==3){
		float outwards=abs(VERTEX.x);
		float flap=sin(a-outwards*1.49);
		VERTEX.y+=flap*outwards*.24;
		VERTEX.z+=outwards*(.28*cos(a-outwards)+.06*sin(f*9.+a));
		VERTEX.x*=1.-.086*flap;
	}else if(kind==9){
		VERTEX.y+=.13*swirl*sin(3.*VERTEX.x+angle_at(1.43)+k+VERTEX.z);
		VERTEX.z+=.14*swirl*cos(5.*VERTEX.x+angle_at(2.1));
	}else if(kind==10){
		VERTEX.y+=sin(a+VERTEX.x*6.+VERTEX.z*4.)*.044*swirl;
		vec3 local_view=normalize(inverse(mat3(MODELVIEW_MATRIX))*vec3(0.,0.,1.));
		float depth=dot(local_view,VERTEX);
		float projection=length(VERTEX-local_view*depth);
		if(family==4 && depth<0.) flicker=smoothstep(.312,.438,projection);
	}else if(kind==11){
		VERTEX.xz+=.086*vec2(sin(VERTEX.y*6.-a+k),cos(VERTEX.y*5.-a+k))*warp;
		VERTEX.y+=.043*swirl*sin(13.*VERTEX.z+angle_at(4.));
	}else if(kind==4){
		VERTEX+=sin(VERTEX.yzx*6.+a+vec3(0.,2.,4.))*.047*swirl;
	}else if(kind==5){
		VERTEX.y+=.043*sin(3.*VERTEX.x+angle_at(1.78)+VERTEX.z*3.);
	}else if(kind==6){
		VERTEX.xz+=.058*vec2(sin(a+VERTEX.y*6.),cos(a+VERTEX.y*6.))*swirl;
	}else if(kind==8){
		VERTEX.xz+=vec2(.13,.065)*sin(angle_at(2.1)+VERTEX.z*3.)*f*f;
	}
}
void fragment(){
	float s=UV.x;
	float d=abs(UV.y*2.-1.);
	float k=COLOR.g*6.28+layer_seed;
	float a=angle_at(4.2);
	vec2 uv=vec2(s*1.35,UV.y*.15+k);
	float n=noise2(advect(uv.yx,.47));
	float wave=.5+.5*cos(s*10.-a+k);
	float head=pow(wave,6.);
	float gain=(.48+.38*n+.52*head)*COLOR.r;
	float core=band(d,.096);
	float flare=band(d,.39);
	float ribbon=band(d,.194);
	if(kind==1 || kind==7){
		gain*=flicker*(1.12+.36*accent_pulse);
		core=band(d,.126);
		flare*=1.19;
	}else if(kind==2){
		float front=period>.01?1.:smoothstep(.0,.24,phase)*1.25;
		float wake=period>.01?0.:smoothstep(.49,1.,phase);
		gain*=smoothstep(wake-.23,wake+.02,s)*(1.-smoothstep(front-.12,front+.10,s))*sat((s+streak-1.)*7.);
		gain*=.68+.54*s+.33*wave;
		flare*=1.28;
	}else if(kind==3 || kind==8){
		float barbs=pow(.5+.5*cos(s*114.-d*6.+k),4.);
		ribbon=band(d,.32)*(.35+barbs*.57);
		gain*=.67+.55*wave;
		core*=.67;
		flare*=1.35;
	}else if(kind==9){
		float haze=turbulence(vec2(1.77*s,UV.y*.396+k),drift_at(1.3)*.17);
		gain*=.71*smoothstep(.15,.83,haze);
		core=0.;
		flare=1.-smoothstep(.0,1.,d);
		ribbon=flare*haze*.54;
	}else if(kind==10 || kind==11){
		vec2 wind=advect(vec2(UV.y*.37+k,s*1.69),.71);
		float eddy=noise2(wind+swirl*field(wind+vec2(.31,.43))*.31);
		float seam=band(eddy-.54,.045);
		core*=.36+.44*seam;
		ribbon=band(d,.38)*(.29+seam*.84);
		flare=band(d,.51)*(.43+.83*eddy);
		gain*=.46+.76*smoothstep(.33,.68,eddy);
		if(kind==10) gain*=flicker*.69;
		if(kind==11) gain*=.71+.29*wave;
	}else if(kind==4 || kind==6){
		float ink=noise2(uv*1.8+.12*drift_at(2.));
		gain*=.58+ink*.84;
		flare*=1.43;
		if(kind==6 && period<.01) gain*=smoothstep(-1.25+phase*2.1,-.96+phase*2.1,height);
	}
	vec3 col=hot_tint*core*(.87+.34*head)+edge_tint*ribbon*.84+main_tint*halo*flare*.83;
	ALBEDO=radiance(col*gain*power);
	ALPHA=1.-smoothstep(.49,1.,d);
	// Light covers what is behind it.
	ALBEDO*=ALPHA;
	ALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
}
