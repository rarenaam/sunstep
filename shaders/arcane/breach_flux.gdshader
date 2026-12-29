// Made by tools/arcane_daylight.gd from breach_flux.gdshader in Arcana. Do not edit.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_premul_alpha;
#include "res://Arcana/Shaders/breach.gdshaderinc"

varying float strength;
varying vec3 tint;
varying vec3 point;

uniform float cover=1.;
void vertex(){
	float tag=UV2.x;
	float k=UV2.y;
	float mark=k*TAU+key*.28;
	float u=UV.x;
	float t=beat;
	vec3 p=VERTEX;
	strength=1.;
	tint=mix(main_tint,edge_tint,.44);
	vec2 expand=vec2(0.);
	if(tag<.5){
		// Interleave two winding directions in front of and behind the lip.
		float winding=k>.6?-1.:1.;
		float wave=sin(14.*u+mark+t*2.);
		float curl=.024*sin(27.*u+mark-t*3.)+.013*cos(73.*u+mark+t*4.);
		float angle=winding*circuit(gate_spin)+.35*sin(t+mark);
		p.xy=turn(angle)*p.xy*(1.+(wave*.034+curl)*swirl);
		p.z+=sin(t*3.+mark+u*7.)*.13;
		if(gateway==7){
			p.z+=2.09*(k-.5);
			p.xy*=.81+.39*k;
		}
		if(gateway==5){
			p.xy*=1.+.36*k;
			p.y*=.19;
			p.z*=2.;
			p.xy=turn(.235)*p.xy;
		}
		p=threshold(p);
		strength=(.31+.255*wave+.083*k)*sin(PI*u);
		if(gateway==6) strength*=.44;
		tint=mix(main_tint,edge_tint,k);
	}else if(tag<1.5){
		// Use object-space noise so the leader stays attached to its return branches.
		float tick=mod(floor(t*36./TAU+.5),36.);
		float arc=fract(t*4./TAU+mark);
		p.xy=turn(.46*sin(t+mark))*p.xy;
		p.z+=.083*sin(mark+t*4.+p.y*9.);
		vec2 flicker=sin(p.yx*24.+vec2(4.,-7.)*tick+mark);
		p.xy+=.036*flicker*swirl;
		p=threshold(p);
		float flash=band(arc-.2,.09)+.53*band(arc-.4,.063);
		strength=(.082+flash*1.57)*(1.-.7*u);
		if(gateway==0 || gateway==2) strength*=1.33;
	}else if(tag<2.5){
		// Pulses cross the threshold in both directions. Offset in view space only
		// after placing the particle in the actual three-dimensional current.
		float f=fract(k+circuit(gate_cycles*(.52+.44*p.y))/TAU);
		float flow=k<.5?f:1.-f;
		float a=mark+flow*(1.17+.46*p.z);
		float size=(.014+.027*p.x*p.x)*mote_size;
		float radius=.82+flow*(.46+.33*p.y);
		float z=(p.z-.5)*(.23+.91*flow);
		p=threshold(vec3(cos(a)*radius,sin(a)*radius,z));
		p.y+=.08*sin(t*3.+mark)+(.26-.16*gravity_bias)*flow*flow;
		expand=turn(a+.54)*UV*vec2(1.67,.76)*size;
		strength=sin(PI*f);
		tint=mix(edge_tint,hot_tint,k);
	}else if(tag<6.5){
		// Gentle breathing, floating sleeves and a flowing lower hem.
		if(tag>3.5 && tag<4.5){
			p.z+=.042*UV.y*UV.y*cos(t*3.+p.x*8.);
			p.y+=.042*UV.y*UV.y*cos(t*2.+u*23.);
		}
		if(tag>4.5 && tag<5.5) p.x+=.073*k*sin(t+p.y*2.)*UV.y;
		p.y+=.03*cos(t*2.);
		p.x+=.02*sin(t+p.y);
		strength=.66;
	}else if(tag<7.5){
		p.xz=turn(circuit(gate_spin)+.4*sin(t+p.y*3.))*p.xz;
		float arrival=gateway==8?1.-u:u;
		strength=sin(PI*u)*(.26+.53*band(fract(arrival+.48*k-t/TAU)-.52,.109));
	}else if(tag<8.5){
		p.xy=turn(circuit(gate_spin)+.23*sin(mark+t))*p.xy;
		p.z+=.12*sin(mark+t*2.+u*6.);
		p=threshold(p);
		float lift=.16*u*u;
		if(gateway==0 || gateway==2) lift*=2.25;
		p.y+=lift;
		strength=pow(max(0.,sin(PI*u)),.7)*(.48+.24*cos(mark+t*2.));
	}else{
		float a=u*TAU;
		p.xy*=1.+.014*UV.y*sin(7.*a+t);
		p.z*=.91+.22*sin(8.*a+t)+.17*cos(11.*a-t*3.);
		if(gateway==7) p.z*=2.83;
		p=threshold(p);
		float facing=abs(dot(normalize(MODELVIEW_MATRIX[2].xyz),normalize(MODELVIEW_MATRIX[3].xyz)));
		strength=.11+.47*(1.-smoothstep(.05,.94,facing));
	}
	point=p;
	vec4 v=MODELVIEW_MATRIX*vec4(p,1.);
	v.xy+=expand*length(MODEL_MATRIX[1].xyz);
	POSITION=PROJECTION_MATRIX*v;
}

void fragment(){
	float tag=UV2.x;
	float d=abs(UV.y);
	vec3 col=vec3(0.);
	if(tag>8.5){
		vec2 uv=vec2(2.*UV.x,UV.y*.15);
		vec2 drift=.11*vec2(cos(beat),sin(beat));
		float n=noise2(uv+drift+key*.037);
		float roll=noise2(uv*2.+n*.18-drift);
		float line=band(UV.y+(roll-.5)*.81,.16);
		float glow=.45+.98*roll;
		col=main_tint*(.27+.43*halo)*glow;
		col+=edge_tint*(line*.61+.38*band(n-.53,.042));
		col+=hot_tint*.63*line*glow;
		col*=1.-smoothstep(.21,1.,d);
	}else if(tag>7.5){
		vec2 q=vec2(UV.x*.61,UV.y*.19);
		float k=UV2.y;
		vec2 drift=vec2(cos(beat+k),sin(beat+k))*.17;
		float n=noise2(q-drift+k);
		float roll=noise2(q*1.73+.33*n*swirl+drift);
		float vein=band(roll-.47,.045);
		float gas=sat((.51*n+.49*roll-.37)*3.);
		float fade=1.-smoothstep(.36,1.,d);
		col=main_tint*(.57*gas*gas+.071*halo);
		col+=edge_tint*(.29*vein+.087*gas);
		col*=fade;
	}else if(tag<1.5 || tag>6.5){
		float hair=band(d,tag<.5?.163:.231);
		float aura=band(d,.43)*(1.-smoothstep(.72,1.,d));
		col=tint*(aura*.69*halo+hair*.62)+hot_tint*hair*.73;
	}else if(tag<2.5){
		float r=length(UV);
		col=(tint*.93+hot_tint*.72)*band(r,.27)*(1.-smoothstep(.57,1.,r));
	}else{
		float n=noise2(point.xy*.94+point.z*.34+vec2(.014*key,beat*.093));
		float seam=band(fract(UV.x*8.)-.5,.094);
		float trim=band(fract(UV.y*.975)-.93,.031);
		float cross=band(n-.53,.055);
		float height=point.y*.5+.5;
		float f=beat/TAU;
		float wave=gateway==8?1.32*smoothstep(.04,.48,f):1.23*smoothstep(.46,.93,f);
		float front=wave-height+.32*(n-.5);
		float visible=gateway==8?smoothstep(-.05,.06,front):1.-smoothstep(-.08,.09,front);
		float rim=pow(abs(cos(UV.x*TAU)),4.);
		col=main_tint*(.063+.11*n+.235*cross+.38*rim);
		col+=edge_tint*(.34*trim+.24*seam+.16*cross);
		col+=hot_tint*(.87*band(front,.066)+.19*seam+.19*trim);
		if(tag<3.5){
			col*=.79;
			col+=hot_tint*.79*band(point.y-.811,.016)*band(point.x,.077);
		}
		col*=visible;
	}
	ALBEDO=col*strength*power;
	ALPHA=smoothstep(0.,.023,max(col.r,max(col.g,col.b)));
	// Light covers what is behind it.
	ALBEDO*=ALPHA;
	ALPHA=sat(cover*max(ALBEDO.r,max(ALBEDO.g,ALBEDO.b)));
}
