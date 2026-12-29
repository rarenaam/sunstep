#include "res://Arcana/Shaders/shared.gdshaderinc"

// The lens and the threshold currents share one animated boundary in object space.
// Integer harmonics keep the deformation continuous at both ends of a loop.
uniform int gateway;
uniform float beat;
uniform float gate_spin;
uniform float gate_cycles;
uniform float mote_size;
uniform float gravity_bias;

float circuit(float n){
	float k=round(n);
	return beat*k+(n-k)*sin(beat);
}

vec3 threshold(vec3 p){
	float a=atan(p.y,p.x+.00001);
	float r=length(p.xy);
	float s=key*.13;
	float ripple=sin(a*9.+beat*3.+s)*.021+cos(a*13.-beat*2.)*.012;
	float fold=.062*cos(4.*a+beat+s)+.038*sin(7.*a-beat*2.+s);
	float depth=.081*sin(3.*a+beat+s)+.041*sin(6.*a-beat*2.);
	float distortion=1.;
	if(gateway==0){
		fold+=.072*sin(3.*a-beat+s)+.035*sin(14.*a+beat+s)+.019*sin(21.*a-beat*3.);
		p.x+=.12*p.y+.095*sin(p.y*3.+beat);
		depth*=1.54;
	} else if(gateway==2){
		// Fracture. Independent banks meet in a hairline fault at both ends.
		float seam=abs(fract(p.y*.93+.077*sin(beat+s))-.5)*2.-.5;
		p.x*=1.-.82*smoothstep(.35,1.05,abs(p.y));
		p.x+=.9*seam+.162*sin(12.*p.y+beat+s)+.096*sin(24.*p.y-beat*3.);
		fold*=.97;
	} else if(gateway==3 || gateway==4){
		float t=beat/TAU;
		float aperture=gateway==3?smoothstep(.12,.52,t):1.-smoothstep(.38,.79,t);
		p.x*=mix(.12,1.,aperture);
		p.x+=.085*(1.-aperture)*sin(p.y*4.+beat);
		distortion=.58+.5*(1.-aperture);
	} else if(gateway==6){
		p.x*=1.-.34*smoothstep(.07,1.06,p.y);
		distortion=.18;
	} else if(gateway==5){
		distortion=.37;
		p.z+=.13*p.x;
	} else {
		distortion=.28;
	}
	p.xy*=1.+distortion*(fold+ripple*warp)*(.72+.28*swirl);
	p.z+=depth*distortion*min(1.,r*1.35);
	return p;
}

