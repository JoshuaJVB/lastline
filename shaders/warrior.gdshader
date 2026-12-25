shader_type spatial;
render_mode cull_back, diffuse_burley;
// The Warriors (art/warrior.py). UV2.x part: 0 trunk, 3/4 legs, 5/6 upper arms, 7 head, 8 jaw, 9 tail, 10/11 lower arms and what they hold; UV2.y: leg 0 thigh 1 shin 2 foot, tail 0..1, +4 on the mirrored side.
instance uniform vec4 act=vec4(0.0);      // steps taken, 0 stands .. 1 walks, 0..1 rears up and roars, 0..1 dead
instance uniform float seed=0.0;
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D dirs : filter_linear_mipmap_anisotropic;
uniform float t=0.0;
varying vec3 at; varying float mul; varying vec3 ax; varying vec3 ay; varying vec3 az;
const vec2 H=vec2(-0.24,1.60), K=vec2(0.24,0.98), F=vec2(-0.33,0.60), T=vec2(0.02,0.0), NECK=vec2(0.50,2.66), ARM=vec2(0.32,2.52), LOW=vec2(0.34,2.18);      // side view (forward, up), as in art/warrior.py
const float STRIDE=3.6, REACH=0.85;      // m: two steps; half of what a foot travels on the ground
vec2 rot(vec2 v, float a){ float c=cos(a), s=sin(a); return vec2(c*v.x-s*v.y,s*v.x+c*v.y); }
float ang(vec2 v){ return atan(v.y,v.x); }
void vertex(){
	float ph=act.x*6.28318, go=act.y, dead=act.w, alive=1.0-dead, rear=act.z*alive, part=UV2.x, along=mod(UV2.y,4.0), flip=UV2.y>3.5?-1.0:1.0, spin=0.0, turn=0.0, idle=(1.0-go)*alive, br=sin(t*1.7+seed*20.0);
	at=VERTEX; vec2 p=VERTEX.zy;
	float bob=(-0.10+0.07*cos(ph*2.0))*go-0.05*idle+0.02*br*idle-0.62*dead, tilt=0.05*sin(ph*2.0+0.6)*go-0.10*go+0.015*br*idle+0.26*rear-0.35*dead;
	if(part>2.5&&part<4.5){
		float side=part>3.5?1.0:0.0, c=fract(act.x+side*0.5), duty=2.0*REACH/STRIDE, f, l=0.0, heel;
		if(c<duty){ f=REACH*(1.0-2.0*c/duty); heel=-0.5*smoothstep(0.55,1.0,c/duty); } else { float s=(c-duty)/(1.0-duty); f=REACH*(2.0*smoothstep(0.0,1.0,s)-1.0); l=0.42*sin(3.14159*pow(s,0.7)); heel=mix(-0.9,0.25,smoothstep(0.1,0.9,s)); }
		f=mix((side-0.5)*0.42,f,go); l*=go; heel*=go; f=mix(f,side*0.7-0.2,dead); heel=mix(heel,0.8,dead);
		vec2 h=H+vec2(0.0,bob), hock=vec2((F.x+T.x)*0.5+f,l)-rot(T-F,heel)+vec2((T.x-F.x)*0.5,0.0), u=K-H, w=F-K, d=hock-h; float a=length(u), e=length(w), len=clamp(length(d),0.45*(a+e),a+e-0.005), g=ang(d), bend=sign(u.x*w.y-u.y*w.x);
		float ta=g-bend*acos(clamp((a*a+len*len-e*e)/(2.0*a*len),-1.0,1.0)), tb; vec2 k=h+a*vec2(cos(ta),sin(ta)); hock=h+normalize(d)*len; tb=ang(hock-k);
		float r=along<0.5?ta-ang(u):(along<1.5?tb-ang(w):heel); vec2 from=along<0.5?H:(along<1.5?K:F), to=along<0.5?h:(along<1.5?k:hock); p=to+rot(p-from,r); spin=r;
	} else {
		if(part>4.5&&part<6.5){ float s=part>5.5?1.0:-1.0, r=0.13*sin(ph+s*1.3)*go+0.05*sin(t*0.9+s+seed*9.0)*idle+0.42*rear-0.7*dead; p=ARM+rot(p-ARM,r); spin=r; VERTEX.x+=s*0.16*rear*smoothstep(0.3,1.0,abs(at.x)); }
		else if(part>9.5){ float s=part>10.5?-1.0:1.0, r=-0.08*sin(ph+s*1.3)*go+0.04*sin(t*1.1+s*2.0)*idle+0.20*rear-0.8*dead; p=LOW+rot(p-LOW,r); spin=r; }
		else if(part>6.5&&part<8.5){
			float r=-tilt*0.8+0.04*sin(ph*2.0)*go+0.10*rear-0.5*dead; turn=(0.42*sin(t*0.45+seed*30.0)+0.18*sin(t*1.13+seed*11.0))*idle*(1.0-rear);      // waiting: looks about
			if(part>7.5){ vec2 j=vec2(0.66,2.52); float o=-(0.10+0.05*br+0.55*rear+0.35*dead); p=j+rot(p-j,o); spin=o; }
			p=NECK+rot(p-NECK,r); spin+=r; float x=VERTEX.x, z=p.x-NECK.x, c=cos(turn), s=sin(turn); VERTEX.x=c*x+s*z; p.x=NECK.x-s*x+c*z;
		}
		else if(part>8.5&&part<9.5){ VERTEX.x+=along*along*(0.55*sin(ph-along*2.2)*go+0.45*sin(t*0.8+seed*7.0-along*2.5)*idle); p.y+=along*(0.08*sin(ph*2.0-along*2.0)*go+0.35*rear); p.y=mix(p.y,max(p.y-0.2,0.72),dead); }
		p=H+rot(p-H,tilt*(part>8.5&&part<9.5?1.0-along:1.0))+vec2(0.0,bob*(part>8.5&&part<9.5?1.0-along:1.0)); spin+=tilt;
	}
	VERTEX.zy=p; NORMAL.zy=rot(NORMAL.zy,spin);
	mat3 w=mat3(VIEW_MATRIX)*mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz)); vec2 fz=rot(vec2(1.0,0.0),spin), fy=rot(vec2(0.0,1.0),spin); float c=cos(turn), s=sin(turn);
	ax=w*vec3(c,0.0,-s)*flip; ay=w*vec3(s*fy.x,fy.y,c*fy.x); az=w*vec3(s*fz.x,fz.y,c*fz.x); mul=(0.62+0.38*smoothstep(0.0,1.6,at.y))*mix(1.0,0.6,dead);
}
void fragment(){
	vec4 s=texture(skin,UV); vec3 d=texture(dirs,UV).xyz*2.0-1.0; NORMAL=normalize(ax*d.x+ay*d.y+az*d.z); ALBEDO=s.rgb*mul; ROUGHNESS=1.0-0.75*s.a; SPECULAR=0.4;
}
