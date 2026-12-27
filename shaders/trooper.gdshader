shader_type spatial;
render_mode cull_back;
// The sculpted men (art/guard.py). UV: texture. UV2.x part: 0 body 1 left leg 2 right leg 3 arms 4 coat skirt 5 head 6 gun; UV2.y: leg 0 thigh 1 shin 2 boot, skirt 0 waist..1 hem; +4 on the mirrored side.
varying float mul; varying vec3 at; varying vec3 ax; varying vec3 ay; varying vec3 az;
uniform sampler2D skin : source_color, filter_linear_mipmap; uniform sampler2D dirs : filter_linear_mipmap;
uniform float t;
uniform bool has_feet=false;
uniform float lift=1.0;         // from high up the living are drawn larger, paler and with less haze, so that one sees which trenches are manned. Ours
varying float far_;
uniform sampler2D feet : filter_nearest, repeat_disable;   // per man, front/looks.gd: cycles walked, speed m/s, gun up 0..1, what he does (0 nothing, 1 hands on a stretcher, 2 at a machine gun, 3 lies) + kick*0.5
const float HIP=0.86, KNEE=0.45, ANKLE=0.09, REACH=0.40, TAU_=6.28318;
vec2 turn(vec2 zy, float a){ float c=cos(a), s=sin(a); return vec2(s*zy.y+c*zy.x, c*zy.y-s*zy.x); }   // zy; a>0 swings what hangs below forward (-Z)
vec2 foot(float ph, float v, float go){
	float duty=2.0*REACH/(1.0+0.32*v), p=fract(ph);
	if(p<duty) return vec2(REACH*(1.0-2.0*p/duty),0.0)*go;
	float s=(p-duty)/(1.0-duty); return vec2(REACH*(2.0*smoothstep(0.0,1.0,s)-1.0),(0.08+0.05*v)*sin(3.14159*pow(s,0.75)))*go;
}
void leg(vec2 f, float hy, out float th, out float sh){
	float a=HIP-KNEE, b=KNEE-ANKLE; vec2 d=vec2(f.x,hy-ANKLE-f.y); float l=clamp(length(d),0.2,a+b-0.002), g=atan(d.x,d.y);
	th=g+acos(clamp((a*a+l*l-b*b)/(2.0*a*l),-1.0,1.0)); sh=g-acos(clamp((b*b+l*l-a*a)/(2.0*b*l),-1.0,1.0));
}
mat3 tip(mat3 m, float a){ m[0].zy=turn(m[0].zy,a); m[1].zy=turn(m[1].zy,a); m[2].zy=turn(m[2].zy,a); return m; }
vec3 yaw3(vec3 v, float w){ float c=cos(w), q=sin(w); return vec3(c*v.x+q*v.z,v.y,-q*v.x+c*v.z); }
mat3 yaw(mat3 m, float w){ return mat3(yaw3(m[0],w),yaw3(m[1],w),yaw3(m[2],w)); }
// Arms, as in art/guard.py: shoulder, hand and where the elbow points when aiming; right, then left. UV2.y of an arm: 0 right upper, 1 right fore, 2 left upper, 3 left fore.
const vec3 SHOULDER[2]={vec3(0.235,1.40,0.0),vec3(-0.235,1.40,0.0)}, HAND[2]={vec3(0.105,1.290,-0.205),vec3(0.085,1.335,-0.46)}, POLE[2]={vec3(0.55,-1.0,0.25),vec3(-0.45,-1.0,0.10)}; const float BONE=0.30;
void bend(vec3 sh, vec3 h, vec3 pole, out vec3 e, out mat3 u, out mat3 f){      // elbow, and how upper arm and forearm lie
	vec3 d=h-sh; float l=clamp(length(d),0.12,2.0*BONE-0.003); d=normalize(d); vec3 p=normalize(pole-dot(pole,d)*d), n=cross(d,p); e=sh+d*l*0.5+p*sqrt(BONE*BONE-l*l*0.25);
	vec3 a=normalize(e-sh), b=normalize(sh+d*l-e); u=mat3(a,n,cross(a,n)); f=mat3(b,n,cross(b,n));
}
void vertex(){
	float s=INSTANCE_CUSTOM.x*40.0, up=step(INSTANCE_CUSTOM.w,0.01), ph=t*1.45+s, v=4.0*INSTANCE_CUSTOM.y, aim=1.0-INSTANCE_CUSTOM.y, job=0.0, kick=0.0, low_=0.0, prog=0.0;      // low_: down on one knee; prog: what a gun crew's hands do, 0 at the shells 1 at the gun 2 over the ears
	at=VERTEX; float along=mod(UV2.y,4.0), flip=UV2.y>3.5?-1.0:1.0; mat3 r=mat3(1.0);
	if(has_feet){ vec4 f=texelFetch(feet,ivec2(INSTANCE_ID,0),0); ph=f.x; v=f.y; aim=smoothstep(0.0,1.0,mod(f.z,4.0)); low_=floor(f.z*0.25)/40.0; aim*=1.0-0.75*low_; job=floor(f.w); kick=fract(f.w)*2.0; }
	if(job>5.5&&job<8.5){ prog=v; v=0.0; aim=0.0; }
	if(up<0.5){ aim=0.0; v=0.0; low_=0.0; }
	float go=smoothstep(0.2,1.8,v)*up, bob=go*(-0.055+0.03*cos((ph-0.2)*2.0*TAU_+3.14159)), still=(1.0-go)*up, wide=still*mix(mix(0.03+0.09*fract(s*0.37),0.20+0.10*fract(s*0.73),max(aim,step(1.5,job)*step(job,2.5))),0.31,low_), run=smoothstep(2.6,5.0,v)*up, part=UV2.x;
	bob-=0.776-sqrt(0.59-wide*wide)+0.325*low_; float hy=HIP+bob;      // feet apart, left one in front: the hips come down
	if(part>0.5&&part<2.5){
		if(up<0.5){      // lies as he fell
			float side=part>1.5?1.0:-1.0, rr=fract(s*1.31+side*0.27); VERTEX.x+=side*(HIP-VERTEX.y)*0.32*rr; if(rr>0.6&&along>0.5) VERTEX.x+=side*(KNEE-VERTEX.y)*0.5;
		} else {
			bool right=part>1.5; float th,sh; leg(foot(ph+(right?0.5:0.0),v,go)+vec2(right?-wide:wide,0.0),hy,th,sh); VERTEX.x+=(right?0.22:-0.22)*wide*(1.0-VERTEX.y/HIP); vec2 k=vec2(0.0,hy)+turn(vec2(0.0,KNEE-HIP),th);
			if(along<0.5){ VERTEX.zy=vec2(0.0,hy)+turn(vec2(VERTEX.z,VERTEX.y-HIP),th); r=tip(r,th); }
			else if(along<1.5){ VERTEX.zy=k+turn(vec2(VERTEX.z,VERTEX.y-KNEE),sh); r=tip(r,sh); }
			else { float fa=sh*0.55*max(go,right?low_:0.0); VERTEX.zy=k+turn(vec2(0.0,ANKLE-KNEE),sh)+turn(vec2(VERTEX.z,VERTEX.y-ANKLE),fa); r=tip(r,fa); }
		}
	} else {
		float lean=run*0.16+go*0.05+still*(0.05+0.09*fract(s*0.53))*aim+0.16*low_+(job==2.0?0.17:0.0);
		if(part>3.5&&part<4.5){      // the skirt is pushed by whichever thigh is behind it, and blows about a little
			float th,sh; leg(foot(ph+(VERTEX.x>0.0?0.5:0.0),v,go)+vec2(VERTEX.x>0.0?-wide:wide,0.0),hy,th,sh); float push=-sin(th)*(th>0.0?0.56:0.36)*max(go,still);
			float front=smoothstep(0.05,-0.12,at.z); push=mix(max(push,-0.02),min(push,0.02),front);
			push=mix(push,clamp(push,-0.27,0.10),low_); float drape=mix(along,min(along*2.0,1.25-0.45*along),low_);      // kneeling: out over the knee, then it hangs
			VERTEX.z+=drape*(push*smoothstep(0.0,0.05,abs(at.x))+(0.10*run+0.05*go)*(1.0-front)*step(low_,0.5)+0.012*sin(t*1.7+s+at.x*9.0)*up);
			if(job==3.0) VERTEX.z*=mix(1.0,0.5,along);      // he lies: the coat lies flat
			VERTEX.y+=along*along*abs(push)*0.32;
		}
		if(part>2.5&&part<3.5||part>5.5){     // the gun turns about its butt; the arms reach from the shoulders to where the hands are wanted
			float low=up<0.5?1.9:1.0-aim, a=-0.62*low+lean*aim, w=(up<0.5?0.5*fract(s)-0.1:0.75*low)+0.05*go*sin(ph*TAU_); vec3 butt=vec3(0.12,1.36,0.0), off=vec3(0.05,-0.04,-0.13)*min(low,1.0)+vec3(0.0,0.015,0.05)*kick; mat3 g=yaw(tip(mat3(1.0),a),w);
			if(part>5.5){ VERTEX=job>0.5?vec3(0.0,1.1,0.0):butt+g*(VERTEX-butt)+off; r=g*r; }
			else {
				int q=along>1.5?1:0; float side=q==0?1.0:-1.0; vec3 sh=SHOULDER[q], h=butt+g*(HAND[q]-butt)+off, pole=POLE[q], e0, e1; mat3 u0, f0, u1, f1;
				if(job==1.0||job==4.0){ h=vec3(side*0.31,0.83,job==1.0?0.13:-0.13); pole=vec3(side*0.4,0.0,1.0); }      // stretcher: in front, behind
				else if(job==2.0) h=vec3(side*0.09,1.22,-0.42+0.02*kick);
				else if(job==3.0) h=vec3(side*0.05,1.12,-0.19);
				else if(job==9.0){ h=q==0?vec3(0.38,1.53,-0.30):vec3(0.15,1.47,-0.36); pole=q==0?vec3(1.0,-0.7,0.1):vec3(-0.5,-1.0,-0.2); }      // a machine gun on his shoulder
				else if(job>5.5){      // gun crews: 6 mortar, 7 field gun loader, 8 field gun layer
					vec3 lo=job==8.0?vec3(side*0.13,1.22,-0.40):vec3(side*0.10,0.86,-0.38), hi=job==6.0?vec3(side*0.07,1.50,-0.50):(job==7.0?vec3(side*0.09,1.12,-0.55):lo);
					h=mix(mix(lo,hi,clamp(prog,0.0,1.0)),vec3(side*0.17,1.60,-0.03),clamp(prog-1.0,0.0,1.0)); pole=vec3(side*0.8,-0.6,-0.3*step(1.5,prog));
				}
				else if(low_>0.02&&q==1&&up>0.5) h=mix(h,mix(h+vec3(0.02,-0.12,0.10),vec3(-0.13,1.0,-0.24),0.5+0.5*sin(t*4.0+s)),smoothstep(0.3,0.8,low_));      // changes the magazine
				else if(up<0.5&&q==1) h=INSTANCE_CUSTOM.w<0.5?vec3(-0.04,1.10,-0.19):vec3(-0.60,1.10+0.55*fract(s*2.3),0.06);      // wounded: held to the belly; dead: flung out
				bend(SHOULDER[q],HAND[q],POLE[q],e0,u0,f0); bend(sh,h,pole,e1,u1,f1);
				if(mod(along,2.0)<0.5){ r=u1*transpose(u0); VERTEX=sh+r*(VERTEX-sh); } else { r=f1*transpose(f0); VERTEX=e1+r*(VERTEX-e0); }
			}
		}
		if(part>4.5&&part<5.5){ float w=(1.0-aim)*(0.35*sin(t*0.5+s)+0.15*sin(t*0.23+s*1.7))*up*(1.0-go*0.6), c=cos(w), q=sin(w); VERTEX.xz=vec2(c*VERTEX.x+q*VERTEX.z,-q*VERTEX.x+c*VERTEX.z); r=yaw(r,w); }
		else if(up>0.5&&go<0.5) VERTEX.y+=0.006*sin(t*1.6+s)*smoothstep(1.0,1.4,at.y);      // breathes
		float hang=part>3.5&&part<4.5?1.0-along:1.0; VERTEX.zy=vec2(0.0,1.0)+turn(vec2(VERTEX.z,VERTEX.y-1.0),-lean*hang)+vec2(0.0,bob); r=tip(r,-lean*hang); if(part>3.5&&part<4.5&&up>0.5&&VERTEX.y<0.03){ VERTEX.xz*=1.0+0.35*(0.03-VERTEX.y); VERTEX.y=0.03; }      // the hem lies on the ground
	}
	far_=smoothstep(50.0,260.0,CAMERA_POSITION_WORLD.y)*step(INSTANCE_CUSTOM.w,0.01)*lift; VERTEX*=1.0+0.6*far_;
	NORMAL=r*NORMAL; mat3 w3=mat3(VIEW_MATRIX)*mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz))*r; ax=w3[0]*flip; ay=w3[1]; az=w3[2];
	mul=(0.82+0.36*INSTANCE_CUSTOM.x)*mix(1.0,0.55,step(0.9,INSTANCE_CUSTOM.w));
}
void fragment(){
	vec4 s=texture(skin,UV); vec3 d=texture(dirs,UV).xyz*2.0-1.0; float dist=-VERTEX.z;      // colour + gloss; which way the detailed shape faced, turned along with its part
	vec3 c=mix(s.rgb*mul,vec3(0.105,0.075,0.05),smoothstep(0.70,0.0,at.y)*0.40);      // mud
	c=mix(c,(c+vec3(0.035,0.034,0.028))*2.3,smoothstep(14.0,55.0,dist));      // paler from afar, or they vanish in the shadow of their own trench
	NORMAL=normalize(ax*d.x+ay*d.y+az*d.z); ALBEDO=c; ROUGHNESS=1.0-0.7*s.a; SPECULAR=0.4;
	ALBEDO*=1.0+0.5*far_; FOG=vec4(0.180,0.089,0.051,(1.0-exp(-0.0012*length(VERTEX)))*(1.0-0.85*far_));      // the haze of scripts/main.gd, its colour in linear light
}
