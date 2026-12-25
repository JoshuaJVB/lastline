shader_type spatial;
// UV.x = part: 0 body, 1 left leg, 2 right leg (above the knee thigh, below it shin).
varying vec3 col;
uniform float t;
uniform bool has_feet=false;                       // front/looks.gd: what each man's feet do. Older scenes run on the clock instead
uniform sampler2D feet : filter_nearest, repeat_disable;   // per man: cycles walked, speed m/s, -, -
const float HIP=0.84, KNEE=0.45, ANKLE=0.08, REACH=0.40, TAU_=6.28318;
vec2 turn(vec2 zy, float a){ float c=cos(a), s=sin(a); return vec2(s*zy.y+c*zy.x, c*zy.y-s*zy.x); }   // a>0 swings what hangs below forward (-Z)
// Where the foot is under the hip: on the ground it goes back exactly as fast as the man goes forward, then swings through the air. x forward, y up.
vec2 foot(float ph, float v, float go){
	float duty=2.0*REACH/(1.0+0.32*v), p=fract(ph);
	if(p<duty) return vec2(REACH*(1.0-2.0*p/duty),0.0)*go;
	float s=(p-duty)/(1.0-duty); return vec2(REACH*(2.0*smoothstep(0.0,1.0,s)-1.0),(0.10+0.05*v)*sin(3.14159*pow(s,0.75)))*go;
}
void vertex(){
	// INSTANCE_CUSTOM: seed, running, heavy, dead
	float s=INSTANCE_CUSTOM.x*40.0, up=1.0-INSTANCE_CUSTOM.w, ph=t*1.45+s, v=4.0*INSTANCE_CUSTOM.y;
	if(has_feet){ vec4 f=texelFetch(feet,ivec2(INSTANCE_ID,0),0); ph=f.x; v=f.y; }
	float go=smoothstep(0.2,1.8,v)*up, bob=go*(-0.055+0.03*cos((ph-0.2)*2.0*TAU_+3.14159));
	if(UV.x>0.5&&UV.x<2.5&&go>0.001){
		vec2 f=foot(ph+(UV.x>1.5?0.5:0.0),v,go); float a=HIP-KNEE, b=KNEE-ANKLE, hy=HIP+bob;
		vec2 d=vec2(f.x,hy-ANKLE-f.y); float l=clamp(length(d),0.2,a+b-0.002), g=atan(d.x,d.y);
		float th=g+acos(clamp((a*a+l*l-b*b)/(2.0*a*l),-1.0,1.0)), sh=g-acos(clamp((b*b+l*l-a*a)/(2.0*b*l),-1.0,1.0));
		vec2 k=vec2(0.0,hy)+turn(vec2(0.0,-a),th);
		if(VERTEX.y>=KNEE-0.001){ VERTEX.zy=vec2(0.0,hy)+turn(vec2(VERTEX.z,VERTEX.y-HIP),th); NORMAL.zy=turn(NORMAL.zy,th); }
		else { VERTEX.zy=k+turn(vec2(VERTEX.z,VERTEX.y-KNEE),sh); NORMAL.zy=turn(NORMAL.zy,sh); }
	} else VERTEX.y+=bob;
	VERTEX.x+=sin(t*0.9+s)*0.02*max(VERTEX.y-0.8,0.0)*up;
	col=COLOR.rgb*(0.8+0.4*INSTANCE_CUSTOM.x)*mix(1.0,0.4,INSTANCE_CUSTOM.w);
}
void fragment(){ ALBEDO=col; ROUGHNESS=0.85; }
