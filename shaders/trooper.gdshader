shader_type spatial;
render_mode cull_back;
// The sculpted men (art/guard.py). UV: texture. UV2.x part: 0 body 1 left leg 2 right leg 3 arms 4 coat skirt 5 head 6 gun; UV2.y: leg 0 thigh 1 shin 2 boot, skirt 0 waist..1 hem; +4 on the mirrored side.
varying float mul; varying vec3 at; varying vec3 ax; varying vec3 ay; varying vec3 az;
uniform sampler2D skin : source_color, filter_linear_mipmap; uniform sampler2D dirs : filter_linear_mipmap;
uniform float t;
uniform bool has_feet=false;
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
void vertex(){
	float s=INSTANCE_CUSTOM.x*40.0, up=step(INSTANCE_CUSTOM.w,0.01), ph=t*1.45+s, v=4.0*INSTANCE_CUSTOM.y, aim=1.0-INSTANCE_CUSTOM.y, job=0.0, kick=0.0;
	at=VERTEX; float along=mod(UV2.y,4.0), flip=UV2.y>3.5?-1.0:1.0; mat3 r=mat3(1.0);
	if(has_feet){ vec4 f=texelFetch(feet,ivec2(INSTANCE_ID,0),0); ph=f.x; v=f.y; aim=smoothstep(0.0,1.0,f.z); job=floor(f.w); kick=fract(f.w)*2.0; }
	if(up<0.5){ aim=0.0; v=0.0; }
	float go=smoothstep(0.2,1.8,v)*up, bob=go*(-0.055+0.03*cos((ph-0.2)*2.0*TAU_+3.14159)), hy=HIP+bob, run=smoothstep(2.6,5.0,v)*up, part=UV2.x;
	if(part>0.5&&part<2.5){
		if(up<0.5){      // lies as he fell
			float side=part>1.5?1.0:-1.0, rr=fract(s*1.31+side*0.27); VERTEX.x+=side*(HIP-VERTEX.y)*0.32*rr; if(rr>0.6&&along>0.5) VERTEX.x+=side*(KNEE-VERTEX.y)*0.5;
		} else if(go>0.001){
			float th,sh; leg(foot(ph+(part>1.5?0.5:0.0),v,go),hy,th,sh); vec2 k=vec2(0.0,hy)+turn(vec2(0.0,KNEE-HIP),th);
			if(along<0.5){ VERTEX.zy=vec2(0.0,hy)+turn(vec2(VERTEX.z,VERTEX.y-HIP),th); r=tip(r,th); }
			else if(along<1.5){ VERTEX.zy=k+turn(vec2(VERTEX.z,VERTEX.y-KNEE),sh); r=tip(r,sh); }
			else { float fa=sh*0.55; VERTEX.zy=k+turn(vec2(0.0,ANKLE-KNEE),sh)+turn(vec2(VERTEX.z,VERTEX.y-ANKLE),fa); r=tip(r,fa); }
		}
	} else {
		float lean=run*0.16+go*0.05;
		if(part>3.5&&part<4.5){      // the skirt is pushed by whichever thigh is behind it, and blows about a little
			float th,sh; leg(foot(ph+(VERTEX.x>0.0?0.5:0.0),v,go),hy,th,sh); float push=-sin(th)*0.34*go;
			float front=smoothstep(0.05,-0.12,at.z); push=mix(max(push,-0.02),min(push,0.02),front);
			VERTEX.z+=along*(push*smoothstep(0.0,0.12,abs(at.x))+(0.10*run+0.05*go)*(1.0-front)+0.012*sin(t*1.7+s+at.x*9.0)*up);
			VERTEX.y+=along*along*abs(push)*0.25;
		}
		if(part>2.5&&part<3.5||part>5.5){     // arms and gun turn about the shoulders
			float low=1.0-aim; vec2 p=vec2(0.0,1.40);
			if(job==1.0){ if(part>5.5) VERTEX=vec3(0.0,1.1,0.0); VERTEX.x*=1.0+0.9*smoothstep(-0.05,-0.3,at.z)*(part<5.5?1.0:0.0); low=1.55; }
			else if(job==2.0) low=0.12; if(up<0.5) low=2.15;
			float a=-0.62*low; VERTEX.zy=p+turn(vec2(VERTEX.z,VERTEX.y-p.y),a); r=tip(r,a);
			if(job!=1.0){ float w=(up<0.5?0.5*fract(s)-0.1:0.75*low*step(job,0.5))+0.06*go*sin(ph*TAU_), c=cos(w), q=sin(w); VERTEX.xz=vec2(c*VERTEX.x+q*VERTEX.z,-q*VERTEX.x+c*VERTEX.z); r=yaw(r,w); VERTEX.z-=0.06*low; }
			VERTEX.z+=kick*0.05; VERTEX.y+=kick*0.015;
		}
		if(part>4.5&&part<5.5){ float w=(1.0-aim)*(0.35*sin(t*0.5+s)+0.15*sin(t*0.23+s*1.7))*up*(1.0-go*0.6), c=cos(w), q=sin(w); VERTEX.xz=vec2(c*VERTEX.x+q*VERTEX.z,-q*VERTEX.x+c*VERTEX.z); r=yaw(r,w); }
		else if(up>0.5&&go<0.5) VERTEX.y+=0.006*sin(t*1.6+s)*smoothstep(1.0,1.4,at.y);      // breathes
		if(job==2.0) lean+=0.22;
		float hang=part>3.5&&part<4.5?1.0-along:1.0; VERTEX.zy=vec2(0.0,1.0)+turn(vec2(VERTEX.z,VERTEX.y-1.0),-lean*hang)+vec2(0.0,bob); r=tip(r,-lean*hang);
	}
	NORMAL=r*NORMAL; mat3 w3=mat3(VIEW_MATRIX)*mat3(normalize(MODEL_MATRIX[0].xyz),normalize(MODEL_MATRIX[1].xyz),normalize(MODEL_MATRIX[2].xyz))*r; ax=w3[0]*flip; ay=w3[1]; az=w3[2];
	mul=(0.82+0.36*INSTANCE_CUSTOM.x)*mix(1.0,0.55,step(0.9,INSTANCE_CUSTOM.w));
}
void fragment(){
	vec4 s=texture(skin,UV); vec3 d=texture(dirs,UV).xyz*2.0-1.0; float dist=-VERTEX.z;      // colour + gloss; which way the detailed shape faced, turned along with its part
	vec3 c=mix(s.rgb*mul,vec3(0.105,0.075,0.05),smoothstep(0.70,0.0,at.y)*0.40);      // mud
	c=mix(c,(c+vec3(0.035,0.034,0.028))*2.3,smoothstep(14.0,55.0,dist));      // paler from afar, or they vanish in the shadow of their own trench
	NORMAL=normalize(ax*d.x+ay*d.y+az*d.z); ALBEDO=c; ROUGHNESS=1.0-0.7*s.a; SPECULAR=0.4;
}
