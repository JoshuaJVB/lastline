shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// The swarm of front/ (front/figures.gd). UV.x part: 0 trunk, 1-4 legs, 5/6 scythes, 7 head, 8 jaw, 9 tail, 10 small arms; UV.y: leg 0 thigh 1 shin 2 foot, tail 0..1.
// UV2.x: 0 flesh 1 shell 2 bone 3 eye 4 maw. INSTANCE_CUSTOM as horde.glsl writes it: step phase, seed, blow 0..1 (-1 led, -2 in shock), dead.
varying vec3 col; varying vec3 at; varying float kind; varying vec3 lit;
uniform float tint=1.0;
uniform vec2 rig[8];            // side view (forward, up): hip, knee, hock, toe of the front pair, then the hind pair
uniform float reach=0.5;        // m a foot travels on the ground, half of it
uniform vec2 shoulder; uniform vec2 neck; uniform float lift;
uniform vec3 shell_col; uniform vec3 edge_col; uniform vec3 flesh_col; uniform vec3 bone_col;
const float STRIDE=3.307;       // m a step cycle covers: horde.glsl turns the phase 1.9 for every metre
vec2 rot(vec2 v, float a){ float c=cos(a), s=sin(a); return vec2(c*v.x-s*v.y,s*v.x+c*v.y); }   // (forward, up), a>0 lifts what is in front
float ang(vec2 v){ return atan(v.y,v.x); }
void vertex(){
	float ph=INSTANCE_CUSTOM.x, seed=INSTANCE_CUSTOM.y, dead=INSTANCE_CUSTOM.w, alive=1.0-dead, at_=max(INSTANCE_CUSTOM.z,0.0);
	float led=step(INSTANCE_CUSTOM.z,-0.5)*step(-1.5,INSTANCE_CUSTOM.z)*alive, shock=step(INSTANCE_CUSTOM.z,-1.5)*alive;
	float rear=smoothstep(0.0,0.6,at_)*(1.0-smoothstep(0.78,0.9,at_)), hit=smoothstep(0.78,0.95,at_), part=UV.x;
	at=VERTEX; kind=UV2.x; vec2 p=VERTEX.zy, nn=NORMAL.zy;
	float bob=(0.05*cos(ph*2.0)-0.05)*alive, tilt=(0.07*sin(ph*2.0+0.6)+0.30*rear-0.28*hit)*alive; vec2 pivot=vec2(-0.2,lift), push=vec2(-0.16*rear+0.42*hit,0.0)*alive;
	if(part>0.5&&part<4.5){
		int q=int(part-0.5), b=(q/2)*4; vec2 H=rig[b], K=rig[b+1], F=rig[b+2], T=rig[b+3]; float side=float(q&1), c=fract(ph/6.28318+(b==0?0.52:0.0)+side*(rig[0]==vec2(0.0)?0.5:0.22)+seed*7.0);
		float duty=2.0*reach/STRIDE, f, l=0.0, heel;      // the foot on the ground goes back exactly as fast as the bug goes forward
		if(c<duty){ f=reach*(1.0-2.0*c/duty); heel=-0.5*smoothstep(0.55,1.0,c/duty); } else { float s=(c-duty)/(1.0-duty); f=reach*(2.0*smoothstep(0.0,1.0,s)-1.0); l=(rig[0]==vec2(0.0)?0.34:0.22)*sin(3.14159*pow(s,0.7)); heel=mix(-0.9,0.25,smoothstep(0.1,0.9,s)); }
		vec2 h=pivot+rot(H-pivot,tilt)+vec2(0.0,bob)+push*0.4, foot_=T-F, hock;
		if(dead>0.5){ hock=H+vec2(0.16+0.1*sin(seed*40.0+part),-0.24); heel=1.1; h=H; }      // legs drawn up, as dead insects do
		else hock=vec2((b==0?0.25:0.0)+(F.x+T.x)*0.5+f,l)-rot(foot_,heel)+vec2((T.x-F.x)*0.5,0.0);
		vec2 u=K-H, w=F-K, d=hock-h; float a=length(u), e=length(w), len=clamp(length(d),(rig[0]==vec2(0.0)?0.48:0.60)*(a+e),a+e-0.005), g=ang(d), bend=sign(u.x*w.y-u.y*w.x);
		float ta=g-bend*acos(clamp((a*a+len*len-e*e)/(2.0*a*len),-1.0,1.0)), tb; vec2 k=h+a*vec2(cos(ta),sin(ta)); hock=h+normalize(d)*len; tb=ang(hock-k);
		float r=UV.y<0.5?ta-ang(u):(UV.y<1.5?tb-ang(w):heel); vec2 from=UV.y<0.5?H:(UV.y<1.5?K:F), to=UV.y<0.5?h:(UV.y<1.5?k:hock);
		p=to+rot(p-from,r); nn=rot(nn,r);
	} else {
		if(part>4.5&&part<6.5){ float s=part>5.5?1.0:-1.0; float r=(0.16*sin(ph+s*0.9)+0.75*rear-1.15*hit)*alive-dead*0.5; p=shoulder+rot(p-shoulder,r); nn=rot(nn,r); VERTEX.x+=s*(0.12*rear-0.10*hit); }
		else if(part>6.5&&part<8.5){ float r=(-tilt*0.7+0.08*sin(ph*2.0))-dead*0.4; if(part>7.5){ vec2 j=neck+vec2(0.12,-0.10); float o=-(0.10+0.25*fract(seed*13.0)+0.45*rear+0.2*hit); p=j+rot(p-j,o); nn=rot(nn,o); } p=neck+rot(p-neck,r); nn=rot(nn,r); VERTEX.x+=0.05*sin(ph+seed*9.0)*alive; }
		else if(part>8.5&&part<9.5){ VERTEX.x+=UV.y*UV.y*0.34*sin(ph-UV.y*2.2); p.y+=UV.y*0.10*sin(ph*2.0-UV.y*2.0)*alive; }
		else if(part>9.5){ float r=0.35*sin(ph*2.0+at.x*6.0)*alive; vec2 j=shoulder-vec2(0.0,0.22); p=j+rot(p-j,r); }
		p=pivot+rot(p-pivot,tilt)+vec2(0.0,bob)+push; nn=rot(nn,tilt);
	}
	// horde.glsl turns the dead over about the point between their feet: that would put the body under the ground. It turns about its middle instead.
	p.y-=dead*(lift+0.16)*0.5*(1.0-normalize(MODEL_MATRIX[1].xyz).y);
	VERTEX.zy=p; NORMAL.zy=nn;
	vec3 sh=shell_col*(0.7+0.6*seed), fl=flesh_col*(0.75+0.5*fract(seed*7.0));
	col=kind<0.5?fl:(kind<1.5?sh:(kind<2.5?bone_col:(kind<3.5?vec3(0.9,0.35,0.05):vec3(0.24,0.035,0.03))));
	col*=mix(1.0,0.5,dead)*(0.5+0.5*smoothstep(0.0,1.0,at.y));
	col=mix(col,vec3(0.13,0.025,0.21),tint*led*0.7*step(0.5,kind)*step(kind,1.5)); col=mix(col,vec3(0.42,0.38,0.30),tint*shock*0.7);
	lit=kind>2.5&&kind<3.5?vec3(0.9,0.30,0.04)*0.8*alive:vec3(0.0);
}
float h(vec3 p){ return fract(sin(dot(p,vec3(12.99,78.23,37.72)))*43758.55); }
float n(vec3 p){ vec3 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(mix(h(i),h(i+vec3(1,0,0)),f.x),mix(h(i+vec3(0,1,0)),h(i+vec3(1,1,0)),f.x),f.y),mix(mix(h(i+vec3(0,0,1)),h(i+vec3(1,0,1)),f.x),mix(h(i+vec3(0,1,1)),h(i+vec3(1,1,1)),f.x),f.y),f.z); }
void fragment(){
	if(!FRONT_FACING) NORMAL=-NORMAL;
	vec3 c=col; float rough=0.75; bool shell=kind>0.5&&kind<1.5;
	if(-VERTEX.z<45.0){
		if(shell){ float g=n(vec3(at.x*30.0,at.y*30.0,at.z*7.0)); c=mix(c,edge_col,smoothstep(0.12,0.30,abs(at.x))*0.65+smoothstep(0.6,0.9,g)*0.25); c*=0.75+0.5*g; }
		else if(kind<0.5) c*=(0.7+0.6*n(at*vec3(14.0,14.0,26.0)))*(0.85+0.3*step(0.5,fract(at.z*9.0)));      // ribbed
		else if(kind<2.5) c*=0.7+0.6*n(at*vec3(30.0,12.0,12.0));
	} else if(shell) c=mix(c,edge_col,0.15);
	if(shell) rough=0.5;
	ALBEDO=c; EMISSION=lit; ROUGHNESS=rough; SPECULAR=0.3;
}
