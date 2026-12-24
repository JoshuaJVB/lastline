#[compute]
#version 450
// The tide. Every number here is ours (first guesses, to be tuned by eye), except where noted.
layout(local_size_x = 64) in;

struct Agent { vec4 p; vec4 v; vec4 m; }; // p: xyz,state | v: xyz,timer | m: seed,type,yaw,phase
layout(set=0,binding=0,std430) buffer A { Agent a[]; };
layout(set=0,binding=1,std430) buffer MM { float mm[]; };
layout(set=0,binding=2,std430) buffer Fine { uint fine[]; };
layout(set=0,binding=3,std430) buffer Phi { float phi[]; };
layout(set=0,binding=4,std430) buffer Flags { uint flags[]; };   // 0 open, 1 blocked, 2 held trench
layout(set=0,binding=5,std430) buffer Coarse { uint coarse[]; };
layout(set=0,binding=6,std430) buffer Fire { float fire[]; };     // kills per second per coarse cell
layout(set=0,binding=7,std430) buffer Height { float hgt[]; };    // 1 m heights
layout(set=0,binding=8,std430) buffer Blasts { vec4 blast[]; };   // xyz, radius
layout(set=0,binding=9,std430) buffer Stats { uint alive, ready, killed, leaked, corpses, bolt_kills, bolt_waste, s7; };
// The squad (scripts/squad.gd). Marines: xyz,radius (0 = none) | facing x,z, range, 0
layout(set=0,binding=10,std430) buffer Marines { vec4 marine[]; };
layout(set=0,binding=11,std430) buffer SquadOut { ivec4 contact[8]; uint target[8]; vec4 tpos[8]; };
layout(set=0,binding=12,std430) buffer Shots { vec4 shot[]; };      // origin,marine | spread x,y, id, range
struct Hit { uint best, id, idx, pad; vec4 pos; vec4 vel; };        // pos.w: 1 hit, 0 miss, -1 no target
layout(set=0,binding=13,std430) buffer ShotOut { Hit hit[]; };
layout(set=0,binding=14,std430) buffer Impacts { vec4 impact[]; };  // agent, dir x, dir z, 0
layout(set=0,binding=15,std430) buffer Head { uint head[]; };       // per fine cell: first agent
layout(set=0,binding=16,std430) buffer Next { uint next_[]; };
layout(push_constant,std430) uniform PC { float dt, time; uint mode, n; float spawn_p; uint nblast, frame; float prefill; uint nshot, nimpact, pad0, pad1; } pc;

const int GW = 450, GH = 360;      // 2 m cells
const int CW = 113, CH = 90;       // 8 m cells
const int HW = 900, HH = 720;      // 1 m heights
const int NM = 4;
const uint NONE = 0xffffffffu;
const float NEAR = 45.0;           // m around a marine where xenos are solid to each other
const float BIG_HP = 30.0;         // bolts to kill a big one; the rest die to one
const vec2 ORG = vec2(-450.0, -500.0);

uint pcg(uint v){ uint s=v*747796405u+2891336453u; uint w=((s>>((s>>28u)+4u))^s)*277803737u; return (w>>22u)^w; }
uint rs;
float rnd(){ rs=pcg(rs); return float(rs)/4294967296.0; }

float height(vec2 p){
	vec2 q=clamp(p-ORG,vec2(0),vec2(HW-2,HH-2)); ivec2 i=ivec2(q); vec2 f=q-vec2(i); int k=i.y*HW+i.x;
	return mix(mix(hgt[k],hgt[k+1],f.x),mix(hgt[k+HW],hgt[k+HW+1],f.x),f.y);
}
ivec2 cell(vec2 p){ return clamp(ivec2((p-ORG)*0.5),ivec2(0),ivec2(GW-1,GH-1)); }
int ci(ivec2 c){ c=clamp(c,ivec2(0),ivec2(GW-1,GH-1)); return c.y*GW+c.x; }
int cci(vec2 p){ ivec2 c=clamp(ivec2((p-ORG)/8.0),ivec2(0),ivec2(CW-1,CH-1)); return c.y*CW+c.x; }
float dens(vec2 p){
	vec2 q=(p-ORG)*0.5-0.5; ivec2 i=ivec2(floor(q)); vec2 f=q-vec2(i);
	return mix(mix(float(fine[ci(i)]),float(fine[ci(i+ivec2(1,0))]),f.x),
		mix(float(fine[ci(i+ivec2(0,1))]),float(fine[ci(i+ivec2(1,1))]),f.x),f.y);
}
// The tide comes in streams that drift along the front.
float surge(float x,float t){
	float s=0.5+0.5*sin(x*0.024+t*0.03+2.0*sin(x*0.009-t*0.02));
	return s*s*0.92+0.08;
}
void spawn(inout Agent g, float z){
	float x=0.0;
	for(int i=0;i<8;i++){ x=(rnd()-0.5)*770.0; if(rnd()<surge(x,pc.time-z*0.05)) break; }
	g.p=vec4(x,height(vec2(x,z)),z,1.0); g.v=vec4(0,0,6,0); g.m.z=0.0; g.m.y=g.m.y>0.5?1.0:0.0;
}
void hide(uint i){ for(uint k=0u;k<16u;k++) mm[i*16u+k]=0.0; mm[i*16u+7u]=-100.0; }
void put(uint i, vec3 o, mat3 b, vec4 c){
	uint k=i*16u;
	mm[k]=b[0].x; mm[k+1u]=b[1].x; mm[k+2u]=b[2].x; mm[k+3u]=o.x;
	mm[k+4u]=b[0].y; mm[k+5u]=b[1].y; mm[k+6u]=b[2].y; mm[k+7u]=o.y;
	mm[k+8u]=b[0].z; mm[k+9u]=b[1].z; mm[k+10u]=b[2].z; mm[k+11u]=o.z;
	mm[k+12u]=c.x; mm[k+13u]=c.y; mm[k+14u]=c.z; mm[k+15u]=c.w;
}
mat3 roty(float y){ float c=cos(y),s=sin(y); return mat3(c,0,-s, 0,1,0, s,0,c); }
mat3 rotx(float y){ float c=cos(y),s=sin(y); return mat3(1,0,0, 0,c,s, 0,-s,c); }

float radius(Agent g){ return g.m.y>0.5?1.5:0.42*(0.9+0.35*g.m.x); }
bool sees(vec3 a, vec3 b){
	for(int k=1;k<12;k++){
		vec3 q=mix(a,b,float(k)/12.0);
		if(height(q.xz)>q.y || (flags[ci(cell(q.xz))]==1u && q.y<7.0)) return false;
	}
	return true;
}
bool aim(uint s, out vec3 o, out vec3 d){
	o=shot[s*2u].xyz; d=vec3(0,0,-1); uint t=target[uint(shot[s*2u].w)]; if(t==NONE) return false;
	Agent g=a[t&0x7ffffu]; d=normalize(g.p.xyz+vec3(0,g.m.y>0.5?2.6:0.9,0)-o);
	vec3 r=normalize(vec3(-d.z,0,d.x)); d=normalize(d+r*shot[s*2u+1u].x+vec3(0,1,0)*shot[s*2u+1u].y); return true;
}
float hp(Agent g){ return g.m.y>0.5?BIG_HP:1.0; }

void main(){
	uint i=gl_GlobalInvocationID.x;
	if(pc.mode==0u){
		if(i<uint(GW*GH)){ fine[i]=0u; head[i]=NONE; }
		if(i<uint(CW*CH)) coarse[i]=0u;
		if(i<8u){ contact[i]=ivec4(0); target[i]=NONE; }
		if(i==0u){ alive=0u; ready=0u; corpses=0u; }
		return;
	}
	if(pc.mode==1u){
		if(i>=pc.n) return;
		float s=a[i].p.w;
		if(s==1.0){ int c1=ci(cell(a[i].p.xz)); atomicAdd(fine[c1],1u); next_[i]=atomicExchange(head[c1],i); atomicAdd(coarse[cci(a[i].p.xz)],1u); atomicAdd(alive,1u); }
		else if(s==0.0) atomicAdd(ready,1u); else atomicAdd(corpses,1u);
		return;
	}
	if(pc.mode==2u){ // travel cost to the rear, relaxed in place every frame, so jams and breaches re-route the tide
		if(i>=uint(GW*GH)) return;
		ivec2 c=ivec2(int(i)%GW,int(i)/GW);
		if(c.y==GH-1){ phi[i]=0.0; return; }
		uint f=flags[i];
		if(f==1u){ phi[i]=1e5; return; }
		float cost=1.0+min(float(fine[i]),40.0)*0.06+(f==2u?6.0:0.0);
		float best=1e5;
		for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
			if(x==0&&y==0) continue; ivec2 q=c+ivec2(x,y);
			if(q.x<0||q.y<0||q.x>=GW||q.y>=GH) continue;
			if(x!=0&&y!=0&&(flags[ci(c+ivec2(x,0))]==1u||flags[ci(c+ivec2(0,y))]==1u)) continue;
			best=min(best,phi[ci(q)]+cost*((x!=0&&y!=0)?1.414:1.0));
		}
		phi[i]=best; return;
	}
	if(pc.mode==5u){ // each bolt finds the first body in its path (claimed ones already have a bolt on the way)
		if(i>=pc.n||a[i].p.w!=1.0) return;
		Agent g=a[i]; if(g.v.w>=hp(g)) return;
		for(uint s=0u;s<pc.nshot;s++){
			vec3 o,d; if(!aim(s,o,d)) continue;
			vec2 fd=normalize(d.xz), e=g.p.xz-o.xz; float al=dot(e,fd), r=radius(g);
			if(al<0.0||al>shot[s*2u+1u].w) continue;
			float off=abs(e.x*fd.y-e.y*fd.x); if(off>r) continue;
			float t=max(al-sqrt(r*r-off*off),0.0)/length(d.xz), y=o.y+d.y*t-g.p.y;
			if(y<-0.1||y>(g.m.y>0.5?5.5:1.75)) continue;
			atomicMin(hit[s].best,(uint(clamp(t*100.0,0.0,8191.0))<<19u)|i);
		}
		return;
	}
	if(pc.mode==6u){
		if(i>=pc.nshot) return; vec3 o,d; hit[i].id=uint(shot[i*2u+1u].z);
		if(!aim(i,o,d)){ hit[i].pos=vec4(o,-1.0); return; }
		uint b=hit[i].best;
		if(b==NONE){ hit[i].pos=vec4(o+d*shot[i*2u+1u].w,0.0); hit[i].vel=vec4(0); return; }
		uint k=b&0x7ffffu; hit[i].idx=k; hit[i].pos=vec4(o+d*(float(b>>19u)*0.01),1.0); hit[i].vel=vec4(a[k].v.xyz,0); a[k].v.w+=1.0;
		return;
	}
	if(pc.mode==7u){ // a bolt arrives
		if(i>=pc.nimpact) return; uint k=uint(impact[i].x); Agent g=a[k];
		if(g.p.w!=1.0){ atomicAdd(bolt_waste,1u); return; }
		if(g.m.y>0.5){ g.m.y+=0.01; if(g.m.y<1.0+BIG_HP*0.01-0.005){ a[k].m.y=g.m.y; return; } }
		rs=pcg(k+pc.frame*977u); vec2 dr=impact[i].yz;
		a[k].v=vec4(dr.x*(4.0+4.0*rnd())+rnd()-0.5,2.0+3.0*rnd(),dr.y*(4.0+4.0*rnd())+rnd()-0.5,0.0); a[k].p.w=2.0;
		atomicAdd(killed,1u); atomicAdd(bolt_kills,1u); return;
	}
	if(pc.mode==8u){
		if(i>=8u) return; uint t=target[i];
		tpos[i]=t==NONE?vec4(0):vec4(a[t&0x7ffffu].p.xyz,1.0); return;
	}
	if(i>=pc.n) return;
	rs=pcg(i*1973u+pc.frame*26699u+7u);
	Agent g=a[i];
	if(pc.mode==4u){ // start of battle: the field is already full
		g.m=vec4(rnd(),(i%700u==0u)?1.0:0.0,0.0,rnd()*6.28); g.v=vec4(0); g.p=vec4(0,-100,0,0);
		if(rnd()<pc.prefill) spawn(g,mix(-495.0,-70.0,rnd()));
		a[i]=g; hide(i); return;
	}
	float dt=pc.dt; bool big=g.m.y>0.5;
	if(g.p.w==0.0){
		if(rnd()<pc.spawn_p) spawn(g,-498.0+rnd()*12.0);
		else { a[i]=g; hide(i); return; }
	}
	float sc=big?3.8:0.9+0.35*g.m.x;
	if(g.p.w==1.0){
		vec2 p=g.p.xz; ivec2 c=cell(p); uint f=flags[ci(c)];
		ivec2 jc=cell(p+(vec2(g.m.x,fract(g.m.x*57.3))-0.5)*3.0); if(flags[ci(jc)]==1u) jc=c;
		float h0=phi[ci(jc)]; vec2 dir=vec2(0,0.001);
		for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
			if(x==0&&y==0) continue; float d=h0-phi[ci(jc+ivec2(x,y))];
			if(d>0.0) dir+=normalize(vec2(x,y))*d*d;
		}
		dir=normalize(dir);
		float wob=sin(pc.time*(0.5+g.m.x)+g.m.x*90.0)*0.35; dir=normalize(dir+vec2(-dir.y,dir.x)*wob);
		float here=dens(p);
		vec2 grad=vec2(dens(p+vec2(1.5,0))-dens(p-vec2(1.5,0)),dens(p+vec2(0,1.5))-dens(p-vec2(0,1.5)));
		float ahead=dens(p+dir*2.5);
		float sp=(big?4.2:6.0+2.0*g.m.x)*clamp(1.35-ahead/26.0,0.12,1.0);
		if(f==2u) sp*=0.12;
		vec2 want=dir*sp-grad*0.28*smoothstep(2.0,8.0,here);
		g.v.xz=mix(g.v.xz,want,1.0-exp(-6.0*dt));
		vec2 np=p+g.v.xz*dt;
		if(flags[ci(cell(np))]==1u && f!=1u){
			if(flags[ci(cell(vec2(np.x,p.y)))]!=1u) np.y=p.y;
			else if(flags[ci(cell(vec2(p.x,np.y)))]!=1u) np.x=p.x; else np=p;
		}
		// Close to the squad bodies are solid: xenos push each other apart, and none can stand where a marine stands.
		float md=1e9; for(int q=0;q<NM;q++) if(marine[q*2].w>0.0) md=min(md,distance(np,marine[q*2].xz));
		if(md<NEAR){
			float r=radius(g); vec2 push=vec2(0); int seen=0;
			for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
				ivec2 q=c+ivec2(x,y); if(q.x<0||q.y<0||q.x>=GW||q.y>=GH) continue;
				uint o=head[ci(q)];
				for(int k=0;k<24&&o!=NONE;k++){
					if(o!=i){ vec2 e=np-a[o].p.xz; float R=r+radius(a[o]), l=length(e);
						if(l<R){ push+=(l>0.01?e/l:vec2(cos(float(i)),sin(float(i))))*(R-l)*(a[o].m.y>0.5?1.0:(big?0.05:0.5)); seen++; } }
					o=next_[o];
				}
			}
			push*=smoothstep(NEAR,NEAR-15.0,md); float pl=length(push), mx=9.0*dt; if(pl>mx) push*=mx/pl;
			vec2 sp2=np+push; if(flags[ci(cell(sp2))]!=1u) np=sp2;
			for(int q=0;q<NM;q++){
				vec4 mq=marine[q*2]; if(mq.w<=0.0) continue;
				vec2 e=np-mq.xz; float R=r+mq.w, l=max(length(e),0.01); vec2 en=e/l;
				if(l<R+0.25){
					atomicAdd(contact[q].x,int(-en.x*1000.0)); atomicAdd(contact[q].y,int(-en.y*1000.0)); atomicAdd(contact[q].z,1);
					if(l<R) atomicMax(contact[q].w,int((R-l)*1000.0));
				}
				if(l<R){
					vec2 out_=mq.xz+en*R; if(flags[ci(cell(out_))]!=1u) np=out_;
					float into=dot(g.v.xz,en); if(into<0.0) g.v.xz-=en*into;
					vec2 tg=vec2(-en.y,en.x); g.v.xz+=tg*(dot(tg,dir)>=0.0?1.0:-1.0)*8.0*dt;
				}
				float dist=distance(np,mq.xz); vec4 fc=marine[q*2+1];
				if(dist<fc.z&&g.v.w<hp(g)){
					vec3 eye=mq.xyz+vec3(0,1.75,0), me=vec3(np.x,g.p.y+(big?2.6:0.9),np.y);
					float ang=1.0-dot(normalize(np-mq.xz+vec2(1e-4)),fc.xy);
					float sc2=dist*(0.85+0.3*fract(g.m.x*(311.0+float(q)*77.7)))+ang*7.0;
					if(sees(eye,me)) atomicMin(target[q],(uint(clamp(sc2*100.0,0.0,8191.0))<<19u)|i);
				}
			}
		}
		// Bodies stack where they jam: the crush at a wall becomes a heap.
		float pile=clamp((here-9.0)*0.16,0.0,5.0)*fract(g.m.x*131.7);
		float ty=height(np)+pile; g.p.y=mix(g.p.y,ty,1.0-exp(-8.0*dt)); g.p.xz=np;
		float yaw=atan(g.v.x,g.v.z), dy=mod(yaw-g.m.z+9.42478,6.28319)-3.14159;
		if(length(g.v.xz)>0.4) g.m.z+=dy*(1.0-exp(-7.0*dt));
		g.m.w+=dt*(length(g.v.xz)*1.9/sc+(here>10.0?7.0:0.0));
		int k=cci(np);
		float pk=fire[k]*dt/max(float(coarse[k]),1.0); if(big) pk*=0.03;
		bool dead=rnd()<pk; vec3 kick=vec3((rnd()-0.5)*2.0,1.5+rnd()*2.0,-2.5*rnd());
		for(uint b=0u;b<pc.nblast;b++){
			vec3 d=g.p.xyz-blast[b].xyz; float l=length(d.xz), r=blast[b].w;
			if(l<r&&rnd()<(big?0.15:1.0)){ dead=true; kick=vec3(d.xz/max(l,0.3)*(5.0+rnd()*8.0),0).xzy; kick.y=(1.3-l/r)*(9.0+rnd()*9.0); }
		}
		if(dead){ g.p.w=2.0; g.v=vec4(kick,0); atomicAdd(killed,1u); }
		else if(np.y>216.0){ g.p.w=0.0; atomicAdd(leaked,1u); a[i]=g; hide(i); return; }
		vec4 cd=vec4(g.m.w,g.m.x,g.m.y,0.0);
		mat3 B=roty(g.m.z); if(pile>0.4) B=B*rotx(-0.5*fract(g.m.x*37.0));
		put(i,g.p.xyz,B*mat3(sc,0,0,0,sc,0,0,0,sc),cd);
	} else {
		g.v.w+=dt; float gy=height(g.p.xz);
		if(g.p.w==2.0){
			g.v.y-=18.0*dt; g.p.xyz+=g.v.xyz*dt;
			if(g.p.y<gy+0.15&&g.v.y<0.0){ g.p.y=gy+0.15; g.p.w=3.0; g.v.w=0.0; }
		}
		float ang=g.p.w==2.0?g.v.w*(4.0+6.0*g.m.x):2.6+g.m.x;
		vec3 o=g.p.xyz;
		if(g.p.w==3.0){ float life=18.0+14.0*g.m.x; o.y-=smoothstep(life-4.0,life,g.v.w)*1.2*sc;
			if(g.v.w>life){ g.p.w=0.0; a[i]=g; hide(i); return; } }
		put(i,o,roty(g.m.z+g.m.x*3.0)*rotx(ang)*mat3(sc,0,0,0,sc,0,0,0,sc),vec4(g.m.w,g.m.x,g.m.y,1.0));
	}
	a[i]=g;
}
