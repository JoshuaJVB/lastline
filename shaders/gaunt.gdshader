shader_type spatial;
render_mode cull_back, diffuse_burley;
// The sculpted swarm (art/gaunt.py). UV: texture. UV2.x part: 0 trunk, 3/4 hind legs, 5/6 scythes, 7 head, 8 jaw, 9 tail, 10 small arms, 11 arms and gun of a termagant; UV2.y: leg 0 thigh 1 shin 2 foot, tail 0..1, +4 on the mirrored side.
// INSTANCE_CUSTOM as horde.glsl writes it: step phase, seed, blow 0..1 (-1 led, -2 in shock), dead.
varying vec3 at; varying vec3 mul; varying vec4 over; varying vec3 ax; varying vec3 ay; varying vec3 az;
uniform sampler2D skin : source_color, filter_linear_mipmap; uniform sampler2D dirs : filter_linear_mipmap;
uniform float tint=1.0;
uniform float clear=0.85;        // from far off the living stand out from the ground: how much of the haze they are spared, and the colour they take on there
uniform vec4 far_col : source_color=vec4(0.16,0.05,0.20,0.85);
varying float live;
uniform vec2 rig[8];            // side view (forward, up): hip, knee, hock, toe of the front pair, then the hind pair
uniform float reach=0.5;        // m a foot travels on the ground, half of it
uniform vec2 shoulder; uniform vec2 neck; uniform float lift; uniform bool gun=false;      // gun: a termagant; INSTANCE_CUSTOM.z >= 0 while it stands and shoots = s since its last shot
const float STRIDE=3.307;       // m a step cycle covers: horde.glsl turns the phase 1.9 for every metre
vec2 rot(vec2 v, float a){ float c=cos(a), s=sin(a); return vec2(c*v.x-s*v.y,s*v.x+c*v.y); }   // (forward, up), a>0 lifts what is in front
float ang(vec2 v){ return atan(v.y,v.x); }
void vertex(){
	float ph=INSTANCE_CUSTOM.x, seed=INSTANCE_CUSTOM.y, dead=INSTANCE_CUSTOM.w, alive=1.0-dead, at_=gun?0.0:max(INSTANCE_CUSTOM.z,0.0), stands=gun?step(0.0,INSTANCE_CUSTOM.z)*alive:0.0, kick=stands*exp(-7.0*max(INSTANCE_CUSTOM.z,0.0));
	float led=step(INSTANCE_CUSTOM.z,-0.5)*step(-1.5,INSTANCE_CUSTOM.z)*alive, shock=step(INSTANCE_CUSTOM.z,-1.5)*alive;
	float rear=smoothstep(0.0,0.6,at_)*(1.0-smoothstep(0.78,0.9,at_)), hit=smoothstep(0.78,0.95,at_), part=UV2.x, along=mod(UV2.y,4.0), flip=UV2.y>3.5?-1.0:1.0, spin=0.0;
	live=alive; at=VERTEX; vec2 p=VERTEX.zy, nn=NORMAL.zy;
	float bob=(0.05*cos(ph*2.0)-0.05)*alive, tilt=(0.07*sin(ph*2.0+0.6)+0.30*rear-0.28*hit)*alive; vec2 pivot=vec2(-0.2,lift), push=vec2(-0.16*rear+0.42*hit,0.0)*alive+vec2(-0.10*kick,-0.10*stands); tilt+=0.10*kick-0.06*stands;
	if(part>0.5&&part<4.5){
		int q=int(part-0.5), b=(q/2)*4; vec2 H=rig[b], K=rig[b+1], F=rig[b+2], T=rig[b+3]; float side=float(q&1), c=fract(ph/6.28318+(b==0?0.52:0.0)+side*(rig[0]==vec2(0.0)?0.5:0.22)+seed*7.0);
		float duty=2.0*reach/STRIDE, f, l=0.0, heel;      // the foot on the ground goes back exactly as fast as the bug goes forward
		if(c<duty){ f=reach*(1.0-2.0*c/duty); heel=-0.5*smoothstep(0.55,1.0,c/duty); } else { float s=(c-duty)/(1.0-duty); f=reach*(2.0*smoothstep(0.0,1.0,s)-1.0); l=(rig[0]==vec2(0.0)?0.34:0.22)*sin(3.14159*pow(s,0.7)); heel=mix(-0.9,0.25,smoothstep(0.1,0.9,s)); }
		vec2 h=pivot+rot(H-pivot,tilt)+vec2(0.0,bob)+push*0.4, foot_=T-F, hock;
		if(dead>0.5){ hock=H+vec2(0.16+0.1*sin(seed*40.0+part),-0.24); heel=1.1; h=H; }      // legs drawn up, as dead insects do
		else hock=vec2((b==0?0.25:0.0)+(F.x+T.x)*0.5+f,l)-rot(foot_,heel)+vec2((T.x-F.x)*0.5,0.0);
		vec2 u=K-H, w=F-K, d=hock-h; float a=length(u), e=length(w), len=clamp(length(d),(rig[0]==vec2(0.0)?0.48:0.60)*(a+e),a+e-0.005), g=ang(d), bend=sign(u.x*w.y-u.y*w.x);
		float ta=g-bend*acos(clamp((a*a+len*len-e*e)/(2.0*a*len),-1.0,1.0)), tb; vec2 k=h+a*vec2(cos(ta),sin(ta)); hock=h+normalize(d)*len; tb=ang(hock-k);
		float r=along<0.5?ta-ang(u):(along<1.5?tb-ang(w):heel); vec2 from=along<0.5?H:(along<1.5?K:F), to=along<0.5?h:(along<1.5?k:hock);
		p=to+rot(p-from,r); spin+=r;
	} else {
		if(part>4.5&&part<6.5){ float s=part>5.5?1.0:-1.0; float r=(0.16*sin(ph+s*0.9)+0.75*rear-1.15*hit)*alive-dead*0.5; p=shoulder+rot(p-shoulder,r); spin+=r; VERTEX.x+=s*(0.12*rear-0.10*hit); }
		else if(part>6.5&&part<8.5){ float r=(-tilt*0.7+0.08*sin(ph*2.0))-dead*0.4; if(part>7.5){ vec2 j=neck+vec2(0.12,-0.10); float o=-(0.10+0.25*fract(seed*13.0)+0.45*rear+0.2*hit); p=j+rot(p-j,o); spin+=o; } p=neck+rot(p-neck,r); spin+=r; VERTEX.x+=0.05*sin(ph+seed*9.0)*alive; }
		else if(part>8.5&&part<9.5){ VERTEX.x+=along*along*0.34*sin(ph-along*2.2); p.y+=along*0.10*sin(ph*2.0-along*2.0)*alive; }
		else if(part>10.5){ float r=(-0.55+0.05*sin(ph*2.0))*(1.0-stands)*alive+0.04*stands+0.16*kick-dead*0.9; vec2 j=shoulder; p=j+rot(p-j,r)+vec2(-0.16*kick,0.0); spin+=r; }
		else if(part>9.5){ float r=0.35*sin(ph*2.0+at.x*6.0)*alive; vec2 j=shoulder-vec2(0.0,0.22); p=j+rot(p-j,r); spin+=r; }
		p=pivot+rot(p-pivot,tilt)+vec2(0.0,bob)+push; spin+=tilt;
	}
	// horde.glsl turns the dead over about the point between their feet: that would put the body under the ground. It turns about its middle instead.
	p.y-=dead*(lift+0.16)*0.5*(1.0-normalize(MODEL_MATRIX[1].xyz).y);
	VERTEX.zy=p; NORMAL.zy=rot(nn,spin);
	mat3 w=mat3(VIEW_MATRIX)*mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz)); vec2 fz=rot(vec2(1.0,0.0),spin), fy=rot(vec2(0.0,1.0),spin);
	ax=w*vec3(flip,0.0,0.0); ay=w*vec3(0.0,fy.y,fy.x); az=w*vec3(0.0,fz.y,fz.x);
	mul=vec3(0.75+0.5*seed)*mix(vec3(1.0),vec3(1.10,0.95,0.88),fract(seed*7.0))*mix(1.0,0.5,dead)*(0.55+0.45*smoothstep(0.0,0.9,at.y));
	over=vec4(mix(vec3(0.13,0.025,0.21),vec3(0.42,0.38,0.30),shock),tint*max(led*0.55,shock*0.7));
}
void fragment(){
	vec4 s=texture(skin,UV); vec3 d=texture(dirs,UV).xyz*2.0-1.0;      // colour + gloss; which way the detailed shape faced, turned along with its part
	NORMAL=normalize(ax*d.x+ay*d.y+az*d.z);
	float d_=length(VERTEX), off=smoothstep(90.0,330.0,d_)*live; ALBEDO=mix(mix(s.rgb*mul,over.rgb,over.a),far_col.rgb,far_col.a*off);
	FOG=vec4(0.180,0.089,0.051,(1.0-exp(-0.0012*d_))*(1.0-clear*off));      // the haze of scripts/main.gd, its colour in linear light
	 ROUGHNESS=1.0-0.75*s.a; SPECULAR=0.4;
}
