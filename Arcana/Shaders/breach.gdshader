shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_mix;
#include "res://Arcana/Shaders/breach.gdshaderinc"

varying vec2 drift_uv;
varying vec2 sky_uv;

void vertex(){
	vec3 eye=normalize(-MODELVIEW_MATRIX[3].xyz);
	vec3 axis=vec3(dot(eye,normalize(MODELVIEW_MATRIX[0].xyz)),dot(eye,normalize(MODELVIEW_MATRIX[1].xyz)),dot(eye,normalize(MODELVIEW_MATRIX[2].xyz)));
	drift_uv=axis.xy;
	float r=length(VERTEX.xy);
	// A shallow funnel recedes on either side. Smoothly flatten it when viewed edge-on.
	VERTEX=threshold(VERTEX);
	VERTEX.z-=.36*(1.-smoothstep(.18,1.,r))*smoothstep(-.03,.96,abs(axis.z))*axis.z;
	vec3 sky=(MODELVIEW_MATRIX*vec4(VERTEX,0.)).xyz;
	sky_uv=sky.xy/length(MODELVIEW_MATRIX[1].xyz)-axis.xy*.24;
}

// A stratified field of small, anti-aliased stars. No texture atlas or scene copy.
float sky_stars(vec2 p,float density,float t){
	vec2 cell=floor(p);
	vec2 local=fract(p)-.5;
	vec3 h=fract(vec3(cell.xyx)*vec3(.1031,.1030,.0973));
	h+=dot(h,h.yzx+33.33);
	h=fract((h.xxy+h.yzz)*h.zyx);
	local-=.7*(h.xy-.5);
	float d=length(local);
	float blur=max(.037,fwidth(p.y)*.62+fwidth(p.x)*.31);
	float bright=smoothstep(density,1.,h.z)*(.66+.34*sin(t+h.y*41.));
	return bright*(.23*band(d,.16)+2.22*band(d,blur)*min(.079/blur,1.));
}

vec3 sun_disk(vec2 p,float radius,vec2 light,float n){
	vec2 uv=p/radius;
	float d=length(uv)-1.;
	float altitude=sqrt(max(0.,1.-dot(uv,uv)));
	float face=dot(uv,light)-altitude*.54;
	float stone=n;
	if(detail>0) stone=noise2(uv*.15+.054*altitude+key*.13);
	float rim=band(d,.026);
	float sky=band(d,.14);
	vec3 surface=main_tint*main_tint*(.054+.042*stone);
	surface+=mix(main_tint,edge_tint,stone)*pow(sat(face),1.15)*(.44+.27*stone);
	surface+=main_tint*(.075+.28*sky)*pow(sat(dot(uv,light)),.9);
	if(gateway==6) surface=main_tint*.04;
	float strength=gateway==6?1.:sat(face+.23);
	surface+=strength*(edge_tint*(sky*.75+rim*.73)+hot_tint*rim*.83);
	return surface;
}

vec3 beyond(vec2 p,vec2 eddy,float radius,vec2 orbit){
	// Travel into the aperture: bend the star field behind a nearer layer of cold dust.
	vec2 view=p-.41*drift_uv;
	float well=1.-sat(radius);
	float pull=(gateway==5 || gateway==7)?2.7:1.04;
	vec2 q=turn(pull*well)*(view+warp*eddy*.11);
	vec2 depth=turn(circuit(gate_spin))*q;
	float veil=noise2(q*.37+.067*orbit+key*.028);
	float cloud=noise2(q*.87+eddy*.14-.08*orbit.yx);
	float mist=sat((veil*.62+cloud*.38-.387)*3.34);
	float ribbon=band(q.y+.33*q.x+.14*eddy.x-.15,.23);
	vec3 deep=main_tint*main_tint;
	vec3 space=deep*(.08+.235*mist*mist);
	space+=edge_tint*(.018+.25*ribbon)*mist*mist;
	space+=hot_tint*(.023+.11*ribbon)*pow(mist,6.);
	if(gateway==5){
		space*=.055;
		space+=edge_tint*.66*band(radius-.78,.042)*(.67+.33*cloud);
		space+=main_tint*.5*band(radius-.83,.17);
	}else if(gateway==7){
		float lanes=fract(radius*3.1-beat*2./TAU+eddy.x*.14);
		space+=edge_tint*band(lanes-.44,.064)*sat(1.3-radius);
		space+=hot_tint*band(radius,.094);
	}else{
		float stars=sky_stars(sky_uv*14.+key*.1,.59,beat*2.);
		if(detail>=2) stars+=sky_stars(view*27.-key*.22,.63,beat*3.)*.58;
		space+=(hot_tint*.73+edge_tint*.48)*stars;
		if(gateway==0 || gateway==6){
			// A crescent planet above a second, much nearer, cloud shelf.
			vec2 off=gateway==0?vec2(-.157,.195):vec2(0.,.2);
			float rad=gateway==0?.221:.31;
			vec2 moon=sky_uv-off;
			float d=length(moon)-rad;
			vec2 light=vec2(.81,.59);
			space+=deep*band(d,.186)*(.31+.35*mist);
			if(gateway==6) space+=edge_tint*.23*band(moon.y,.017);
			space=mix(space,sun_disk(moon,rad,light,cloud),1.-smoothstep(.006,.026,d));
			if(gateway==0 && detail>0){
				vec2 small=moon+vec2(-.317,-.127);
				space=mix(space,sun_disk(small,.054,light,veil),1.-smoothstep(.057,.066,length(small)));
			}
			float coast=sky_uv.y+.34+.12*sky_uv.x+eddy.y*.17;
			space+=edge_tint*band(coast,.12)*mist*.46;
			space+=deep*band(coast,.15)*(.31+.41*mist);
			space*=.18+.82*smoothstep(-.27,-.015,coast);
		}else if(gateway==1){
			space+=deep*.077*noise2(depth*.43);
			vec2 star=sky_uv-vec2(.17,.14);
			space+=hot_tint*.47*band(length(star),.073);
			space+=hot_tint*(band(star.x,.006)*band(star.y,.112)+band(star.y,.009)*band(star.x,.125));
		}else if(gateway==2){
			space+=edge_tint*.85*band(p.x+eddy.x,.04)*mist;
		}else{
			vec2 axis=gateway==3?sky_uv:vec2(sky_uv.y,sky_uv.x);
			space+=edge_tint*.46*band(length(axis),.21);
			space+=hot_tint*.82*band(axis.y,.009)*band(axis.x,.23);
		}
	}
	return space;
}

void fragment(){
	vec2 p=UV;
	float r=length(p);
	vec2 orbit=vec2(cos(beat),sin(beat));
	vec2 seed_uv=key*vec2(.013,.029);
	// Broad advection, a twisted secondary flow, then fine combustion along the rim.
	vec2 advect=field(p*.32+seed_uv+.14*orbit);
	vec2 stream=turn(-.63*r+.22*advect.x*swirl)*p;
	vec2 roll=field(stream*.65+seed_uv+.16*advect*warp+.079*orbit.yx);
	float strand=noise2(stream*1.17+.28*roll*swirl-.15*orbit);
	float fine=detail>0?noise2(stream*2.15+.21*advect+.12*orbit.yx):strand;
	float intensity=sat(.27+.67*strand+.28*advect.x+.68*roll.y);
	float d=r-1.+warp*(.112*advect.x+.16*roll.x+.071*(strand-.5));
	if(gateway==5 || gateway==6) d=mix(d,r-1.,.61);
	float inside=1.-smoothstep(-.031,.02,d);
	vec3 space=vec3(0.);
	if(r<1.17) space=beyond(p,advect+roll*.68,r,orbit);
	float core=band(d,.012)*(.47+1.23*intensity);
	float shear=band(d+.032+.043*roll.y,.009);
	float feather=band(d-.057*strand-.035*advect.y,.025);
	float haze=band(d,.136)*(.47+.57*intensity);
	float filaments=band(strand+.35*fine-.63,.046)*band(d,.153);
	float veil=intensity*intensity*band(d,.187);
	if(detail>1){
		float cell=noise2(stream*2.89+.31*roll+.24*advect-.22*orbit);
		filaments+=band(cell-.51,.039)*band(d-.06,.139)*(.22+.55*fine);
		veil*=.46+cell*1.15;
	}
	vec3 col=space*inside;
	if(gateway==6) col*=.83;
	col+=main_tint*(haze*.62*halo+veil*.78+.32*feather);
	col+=edge_tint*(.71*core+.55*shear+.23*feather+.37*filaments+.08*haze);
	col+=hot_tint*(.81*core*intensity+.17*shear+.26*filaments*intensity);
	float outer=1.-smoothstep(1.25,1.475,r);
	float coverage=max(inside,sat(1.66*max(col.r,max(col.g,col.b))));
	ALBEDO=radiance(col/max(coverage,.001)*max(1.,power));
	ALPHA=coverage*outer*sat(power);
}

