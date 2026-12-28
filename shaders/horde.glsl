#[compute]
#version 450
// The swarm on the new ground (front/), grown out of shaders/swarm.glsl. The line it goes for is whichever one the Guard still holds there.
// A bug is either on its own or within range of a synapse creature; the rule is only where it stands.
// Nothing here makes a led bug tougher, faster or stronger: it only sees more and waits for the others. Numbers are ours.
layout(local_size_x = 64) in;
struct Agent { vec4 p; vec4 v; vec4 m; vec4 h; }; // p: xyz,state (0 waiting,1 alive,2 flying,3 lying) | v: xyz,timer (a termagant alive: s until its next shot) | m: seed,kind (0 claws, 1 termagant: shoots),yaw,phase | h: creature or -1, shock left, heading x,z
struct Ray { vec4 o; vec4 d; };                   // origin, how far the ground lets it go | direction, metres it punches on after the first body
layout(set=0,binding=0,std430) buffer A { Agent a[]; };
layout(set=0,binding=1,std430) buffer MM { float mm[]; };
layout(set=0,binding=2,std430) buffer Fine { uint fine[]; };
layout(set=0,binding=3,std430) buffer Phi { float phi[]; };      // travel cost to the trench as a led bug sees it
layout(set=0,binding=4,std430) buffer Flags { uint flags[]; };
layout(set=0,binding=5,std430) buffer Coarse { uint coarse[]; };
layout(set=0,binding=6,std430) buffer Height { float hgt[]; };
layout(set=0,binding=7,std430) buffer Vis { uint vis[]; };       // per 2 m cell: how many guns can hit a bug standing there (+ bit 30 men see it, bit 31 edge); then which guns: 0-31, 32-63, 64-95; then how many guns can hit a creature as tall as a Warrior, +100 if riflemen can
layout(set=0,binding=8,std430) buffer In {
	vec4 cfg;            // spawn chance, share of termagants, chance that a shot of theirs hits a man in a trench at 40 m, 0 the whole front / half the width of the test field (trial/) / below 0: open ground (scarp/), the land decides where they go, and the men on it draw them
	vec4 cfg2;           // guns, men, rays, blasts
	vec4 blast[32];      // xyz, radius
	vec4 node[16];       // the broods of the hive: x,z,radius,alive
	vec4 going[4];       // per brood: seconds into its rush, 0 = none
	vec4 gun[400];       // xyz, crewed | aim x,z, half arc (rad), facing
	vec4 man[1536];      // xyz, 0 none, 0.5 running, 1 rifle, 2+g crew of gun g
	Ray ray[256];
	vec4 col[226];       // every 8 m of x, two each: z of the five lines, z of the one still held
	vec4 fort[8];        // strongpoints: x,z, radius of the trench round it, men in it
	vec4 want[16];       // per brood, for its rush: x,z, 0 the trench as it stands / 1 storm the strongpoint there / 2 slip through there / 3 pin that stretch down, then charge it / 8 at whoever is there, past everybody else / 9 the same, the termagants first, m to either side
	vec4 big[48];        // the big creatures, one by one: xyz, how tall (0 = not there)
};
layout(set=0,binding=9,std430) buffer Out { uint ready, alive, killed, leaked, shock, corpses, pad0, pad1; uint waiting[16], led[16]; uint why[8]; uint blows[1536]; uint best[256]; uint bigat[256]; uint aim[1536]; vec4 tpos[1536]; uint pelt[1536]; uint whizz[1536]; uint gants, darts, standing, pad2; };   // why: deaths by machine gun, rifle, shell; +4 for led bugs | aim: nearest bug each man can see, or n + which big creature | pelt, whizz: termagants' shots that hit each man, and that went close past him | bigat: per ray, cm to the first big creature, then which
layout(set=0,binding=10,std430) buffer Darts { float dart[]; };   // picture data of the termagants' shots, for shaders/spit.gdshader
layout(push_constant,std430) uniform PC { float dt, time; uint mode, n, frame; float prefill, line, pad; } pc;

const int GW=450, GH=720, CW=113, CH=180, HW=900, HH=1440;
const int LINES=5, MEN=1536, NODES=16, BIGS=48, MASKS=3;   // 32 guns a mask
const float WIRE=7.0;            // Defence.BELT
const vec2 ORG=vec2(-450.0,-500.0);
const float NEXT=408.0;          // beyond this the front next door shoots too: without it the swarm creeps round along the edge of the map
const float EDGE=438.0, SPAWN_Z=-470.0, END_Z=930.0;
const float FIGHT_Z=150.0;       // as far back as ways, sight and cover are worked out; whoever passes it has broken through and runs on
const uint SLICES=4u;           // the look at what can be seen from where is spread over this many steps
const float SHOCK=4.0, SCATTER=0.65;
const float SEEN=2.2;            // cost of a metre in one gun's sight, on top of 1
const float WATCHED=4.5;         // cost of a metre the riflemen can see: a dash of 30 m for a better place, not a stream across the open
const float HOT=7.0;             // cost of a metre where a gun is firing right now
const float GUN_RANGE=210.0, RIFLE=112.0;   // Defence.REACH; Garrison.RIFLE_RANGE and a little
const float SIGHT=225.0;         // m a man can see a bug standing about: a good way past the machine guns' 210
const float RUSH_FROM=255.0;
const float BACK=190.0, BACK_TO=245.0;   // what waiting out of range is worth (a metre walked unseen costs 1, in sight 2 to 10), and how far back that goes
const float HOLD_FROM=195.0, HOLD_TO=20.0;  // m from the trench: led bugs wait in cover all through this depth, each at its own
const float LEAF=14.0;          // m of wood a man can see and shoot through; flags = wood
const float ROOMY=6.5;           // m bugs keep clear round a big creature, less while they run
const float BIG_WIDE=0.95;       // m, half as wide as a big creature is hit
const float BIG_GUN=0.55, BIG_RIFLE=0.75;   // a big creature looks this much nearer than a bug at the same distance: men shoot at it first, but not only at it
const float SPIT=82.0;           // m a termagant shoots: fleshborer 18" to the lasgun's 24" (Wahapedia), and our lasguns do 110 m
const float SPIT_EVERY=3.0;      // s, ours
const float STAND=32.0, STAND_TO=72.0;  // m from the trench where termagants stop in a rush, each at its own; sooner where few machine guns reach. Ours
const float AHEAD=4.0, LATER=14.0;   // s: first a wave as wide as the branch stands, which draws the fire; the termagants move up in it, a little ahead; the charge at the stretch they keep down comes this much after (Overmind.LATER). Ours
const float BLIND=16.0;          // m from the trench: up to here a termagant that sees nobody goes on
const float CHARGE=0.6;          // share of the others in that charge
const uint DARTS=4096u; const float DART=80.0;   // drawn at once; m/s
const float BLOW=0.9;            // s to wind up a blow

// Open ground (scarp/). All ours.
const float STEEP=0.75, SLOPE=4.0, CLIFF=1.25, SHUT=1e5;   // rise per metre a bug takes in its stride, and what each further unit of it adds to the cost of a metre; over 6 m as steep as CLIFF nobody gets up at all
const float DEAR=3.5;            // on top of the cost of a metre there
const float CLIMB=3.0;           // m/s upwards on rock
const float LURE=130.0;          // m of detour a man in reach is worth to them
const float LEDGE=4.0;           // m up or down: beyond that a man is out of reach of claws
const float PAST=345.0;          // z behind the last trench of all: whoever gets here has broken through
const float ELBOW=9.0;           // m: they do not all aim for the same blade of grass
bool open_(){ return cfg.w<0.0; }
float wide(){ return cfg.w>0.0?cfg.w:NEXT; }
float edge_(){ return cfg.w>0.0?cfg.w+2.0:EDGE; }
float stout(float tall){ return tall>3.7?1.7:BIG_WIDE; }      // a carnifex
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
float line(float x, int j){ float q=clamp((x+450.0)/8.0,0.0,111.99); int i=int(q); return mix(col[i*2+j/4][j%4],col[i*2+2+j/4][j%4],q-float(i)); }
float line_z(float x){ return line(x,LINES); }
bool in_trench(vec2 p){ for(int j=0;j<LINES;j++) if(abs(p.y-line(p.x,j))<2.0) return true; return false; }
bool cliff(vec2 p){ return uintBitsToFloat(vis[ci(cell(p))+4*GW*GH])>=SHUT; }      // open ground only
// flags: 1 = wood, over 90 = shut, +256 = a trench, +512 = wire, +1024 = dear to go through (ScarpLand.DEARER)
uint ground_(int k){ return flags[k]&255u; }
vec3 muzzle(vec3 m, vec3 t){ vec2 e=normalize(t.xz-m.xz+vec2(1e-4)); return m+vec3(0,1.35,0)+(open_()?vec3(e.x,0,e.y)*0.6:vec3(0,0,-0.6)); }      // over the edge of the trench towards the enemy
bool gant_(Agent g){ return g.m.y>0.5; }
float off(float a){ return mod(a+9.42478,6.28319)-3.14159; }
// How much a strongpoint's trench and wire slow whoever climbs through. Wire stops a few; a mass goes over on the bodies of the first. It is trodden down once nobody is left inside.
float hindered(vec2 p, float crowd){
	for(int f=0;f<8;f++){ if(fort[f].z<=0.0) continue; float r=distance(p,fort[f].xy)-fort[f].z; if(r>WIRE+2.0) continue; if(abs(r)<1.7) return 0.45; if(fort[f].w>0.0&&r>WIRE-2.0) return mix(0.35,1.0,smoothstep(3.0,10.0,crowd)); }
	return 1.0;
}
bool at_fort(vec2 p, float more){ for(int f=0;f<8;f++) if(fort[f].w>0.0&&distance(p,fort[f].xy)<fort[f].z+more) return true; return false; }
// What it is worth to a led bug to wait in this cell: cover near the trench with room left. 1e5 = no place to wait.
float nook(int k, vec2 w){
	float z=line_z(w.x)-w.y; if(vis[k]!=0u||z<HOLD_TO||z>BACK_TO) return 1e5;
	if(z>HOLD_FROM) return BACK+8.0*max(float(fine[k])-6.0,0.0);   // far back there is always room: only worth leaving for cover with places free and a hidden way to it
	return 1.0+(z-HOLD_TO)*0.3+25.0*max(float(fine[k])-5.0,0.0);
}
float dens(vec2 p){
	vec2 q=(p-ORG)*0.5-0.5; ivec2 i=ivec2(floor(q)); vec2 f=q-vec2(i);
	return mix(mix(float(fine[ci(i)]),float(fine[ci(i+ivec2(1,0))]),f.x),mix(float(fine[ci(i+ivec2(0,1))]),float(fine[ci(i+ivec2(1,1))]),f.x),f.y);
}
// A termagant looks for a man it can see from there and shoots at him. False: nobody.
bool spit(vec3 p, uint i, vec4 at){      // at: the stretch the hive wants kept down, if any
	int who=-1; float pd=1e9; vec3 e=p+vec3(0,1.1,0); bool told=(at.z==3.0||at.z>7.5)&&rnd()<0.75;      // now and then at whoever it sees, else some would never get a shot off
	for(int j=0;j<int(cfg2.y);j++) if(man[j].w>0.0){ float l=distance(p.xz,man[j].xz); if(l>SPIT) continue; l*=0.4+rnd(); if(told&&(at.z>7.5?distance(man[j].xz,at.xy)<at.w+5.0:abs(man[j].x-at.x)<at.w)) l*=0.3; if(l<pd){ pd=l; who=j; } }
	if(who<0) return false; vec3 t=man[who].xyz+vec3(0,1.3,0); float l=distance(e.xz,t.xz), leaf=0.0; int N=int(l/1.5)+1;
	for(int k=1;k<N;k++){ vec3 q=mix(e,t,float(k)/float(N)); leaf+=1.5*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||(distance(q.xz,t.xz)>5.0&&height(q.xz)>q.y)) return false; }   // like the men: they look over the edge in front of them
	vec3 to=t; if(rnd()<cfg.z*clamp(40.0/max(l,10.0),0.4,2.0)) atomicAdd(pelt[who],1u); else { float a=rnd()*6.28319, r=0.5+l*0.045*sqrt(rnd()); to+=vec3(cos(a)*r,sin(a)*r*0.5,sin(a)*r*0.4); if(r<1.6) atomicAdd(whizz[who],1u); }
	uint k=(atomicAdd(darts,1u)%DARTS)*16u; vec3 d=to-e;
	dart[k]=d.x; dart[k+1u]=0.0; dart[k+2u]=0.0; dart[k+3u]=e.x; dart[k+4u]=d.y; dart[k+5u]=1.0; dart[k+6u]=0.0; dart[k+7u]=e.y; dart[k+8u]=d.z; dart[k+9u]=0.0; dart[k+10u]=1.0; dart[k+11u]=e.z;
	dart[k+12u]=pc.time; dart[k+13u]=max(length(d)/DART,0.05); dart[k+14u]=rnd(); dart[k+15u]=0.45; return true;
}
void hide(uint i){ for(uint k=0u;k<16u;k++) mm[i*16u+k]=0.0; mm[i*16u+7u]=-100.0; }
void put(uint i, vec3 o, mat3 b, vec4 c){
	uint k=i*16u;
	mm[k]=b[0].x; mm[k+1u]=b[1].x; mm[k+2u]=b[2].x; mm[k+3u]=o.x; mm[k+4u]=b[0].y; mm[k+5u]=b[1].y; mm[k+6u]=b[2].y; mm[k+7u]=o.y;
	mm[k+8u]=b[0].z; mm[k+9u]=b[1].z; mm[k+10u]=b[2].z; mm[k+11u]=o.z; mm[k+12u]=c.x; mm[k+13u]=c.y; mm[k+14u]=c.z; mm[k+15u]=c.w;
}
mat3 roty(float y){ float c=cos(y),s=sin(y); return mat3(c,0,-s, 0,1,0, s,0,c); }
mat3 rotx(float y){ float c=cos(y),s=sin(y); return mat3(1,0,0, 0,c,s, 0,-s,c); }
void spawn(inout Agent g, float z){
	float u=0.0;
	for(int k=0;k<12;k++){ u=(rnd()-0.5)*2.0*(cfg.w>0.0?cfg.w-3.0:NEXT+8.0); float w=0.5+0.5*sin(u*0.05+pc.time*0.11+2.0*sin(u*0.013-pc.time*0.05)); float s=0.5+0.5*sin(u*0.011+pc.time*0.021+1.7*sin(u*0.004-pc.time*0.013)); if(rnd()<(0.12+0.88*w*w)*(0.1+0.9*s*s)) break; }   // comes in streams, and in broad swells that drift along the front
	float x=u, t=(rnd()-0.5)*0.22; g.p=vec4(x,height(vec2(x,z)),z,1.0); g.v=vec4(0,0,6,0); g.m.z=0.0; g.h=vec4(-1.0,0.0,sin(t),cos(t));
	g.m.y=float(pcg(pcg(uint(int(floor((x+rnd()*7.0)/22.0)+64.0)))^uint(int(pc.time/3.0)*7919+int(z<SPAWN_Z+7.0)))%1000u)<cfg.y*1000.0?1.0:0.0;   // termagants come in broods of their own
}
// How dangerous a cell looks: every gun that can hit it, much more where one is firing now.
float danger(int k, vec2 w){
	uint m=vis[k]; float d=0.0; if(m==0u) return 0.0; if((m&0x80000000u)!=0u) d+=2.0*SEEN+0.4*(abs(w.x)-wide()); if((m&0x40000000u)!=0u) d+=WATCHED;
	if((m&127u)!=0u) for(int s=0;s<MASKS;s++){ uint b=vis[k+GW*GH*(s+1)]; while(b!=0u){
		int g=findLSB(b); b&=b-1u; if(gun[(g+s*32)*2].w<0.5) continue; g+=s*32;
		vec2 e=normalize(w-gun[g*2].xz); float c=dot(e,gun[g*2+1].xy); d+=SEEN+HOT*smoothstep(0.970,0.995,c);
	} }
	return d;
}
bool struck(int r, Agent g, float burst, out float t){   // burst: m to the side a heavy round still kills
	vec3 o=ray[r].o.xyz, d=ray[r].d.xyz; vec2 fd=normalize(d.xz), e=g.p.xz-o.xz; float al=dot(e,fd), R=0.42*(0.9+0.35*g.m.x)+burst; t=0.0;
	if(al<0.0||al>ray[r].o.w) return false; float off=abs(e.x*fd.y-e.y*fd.x); if(off>R) return false;
	t=max(al-sqrt(R*R-off*off),0.0)/length(d.xz); float y=o.y+d.y*t-g.p.y; return y>-0.1&&y<1.5;   // bursts go sideways, not down into a crater
}

// own (mode 9): every man covers the stretch in front of him first, so they do not all shoot the same bug.
void main(){
	uint i=gl_GlobalInvocationID.x;
	if(pc.mode==0u){
		if(i<uint(GW*GH)) fine[i]=0u; if(i<uint(CW*CH)) coarse[i]=0u; if(i<uint(CW*CH)) coarse[CW*CH+int(i)]=0u; if(i<256u){ best[i]=0xffffffffu; bigat[i]=0xffffffffu; } if(i<uint(MEN)) aim[i]=0xffffffffu;
		if(i<uint(NODES)){ waiting[i]=0u; led[i]=0u; } if(i==0u){ gants=0u; standing=0u; ready=0u; alive=0u; shock=0u; corpses=0u; } return;
	}
	if(pc.mode==1u){
		if(i>=pc.n) return; float s=a[i].p.w;
		if(s==1.0){ atomicAdd(fine[ci(cell(a[i].p.xz))],1u); if(vis[ci(cell(a[i].p.xz))]!=0u) atomicAdd(coarse[cci(a[i].p.xz)],1u); atomicAdd(coarse[CW*CH+cci(a[i].p.xz)],1u); atomicAdd(alive,1u); if(a[i].m.y>0.5) atomicAdd(gants,1u); }
		else if(s==0.0) atomicAdd(ready,1u); else atomicAdd(corpses,1u); return;
	}
	if(open_()&&(pc.mode==2u||pc.mode==8u)){      // the cost of every way to the far edge, over the whole depth
		if(i>=uint(GW*GH)) return; ivec2 c=ivec2(int(i)%GW,int(i)/GW); vec2 w=ORG+(vec2(c)+0.5)*2.0; uint o=i+uint(4*GW*GH);
		if(pc.mode==8u){ if(uint(c.y)%SLICES!=uint(pc.line)) return; for(int s=0;s<3;s++) vis[i+uint(s*GW*GH)]=0u;      // the fourth keeps what every way costs (mode 14)
		
			float up=max(max(length(vec2(height(w+vec2(1,0))-height(w-vec2(1,0)),height(w+vec2(0,1))-height(w-vec2(0,1))))*0.5,abs(height(w+vec2(1,1))-height(w-vec2(1,1)))*0.354),abs(height(w+vec2(1,-1))-height(w-vec2(1,-1)))*0.354);
			float wall=0.0; for(int s=0;s<4;s++){ vec2 e=s==0?vec2(3,0):s==1?vec2(0,3):s==2?vec2(2.12,2.12):vec2(2.12,-2.12); wall=max(wall,abs(height(w+e)-height(w-e))/6.0); }
			vis[o]=floatBitsToUint(wall>CLIFF||ground_(int(i))>90u?SHUT:1.0+up*0.5+SLOPE*max(up-STEEP,0.0)+1.5*float(ground_(int(i)))+((flags[i]&1024u)!=0u?DEAR:0.0)+max(abs(w.x)-425.0,0.0)*0.5); if(pc.time<0.5) phi[i]=1e5; return; }
		if(pc.mode==2u&&vis[i+uint(2*GW*GH)]==pc.frame){ phi[i]=uintBitsToFloat(vis[i+uint(3*GW*GH)])-LURE; return; } if(w.y>END_Z-5.0){ phi[i]=0.0; return; } float cost=uintBitsToFloat(vis[o])+max(float(fine[i])-3.0,0.0)*0.22, b=1e5; if(cost>=SHUT){ phi[i]=1e5; return; }
		for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ if(x==0&&y==0) continue; ivec2 q=c+ivec2(x,y); if(q.x<0||q.y<0||q.x>=GW||q.y>=GH) continue; b=min(b,phi[ci(q)]+2.0*cost*((x!=0&&y!=0)?1.414:1.0)); }
		phi[i]=b; return;
	}
	if(pc.mode==2u||pc.mode==8u){
		if(i>=uint(GW*GH)) return; ivec2 c=ivec2(int(i)%GW,int(i)/GW); vec2 w=ORG+(vec2(c)+0.5)*2.0;
		if(pc.mode==8u&&uint(c.y)%SLICES!=uint(pc.line)) return;
		if(w.y<SPAWN_Z-15.0||w.y>FIGHT_Z){ phi[i]=1e5; if(pc.mode==8u){ vis[i]=0u; vis[i+uint(GW*GH)]=0u; vis[i+uint(2*GW*GH)]=0u; vis[i+uint(3*GW*GH)]=0u; vis[i+uint(4*GW*GH)]=0u; } return; }
		if(pc.mode==8u){ // which guns can hit a bug here (only recomputed when a gun is lost)
			uint m=0u; uvec3 who=uvec3(0u);
			for(int g=0;g<int(cfg2.x);g++){
				vec3 e=gun[g*2].xyz; if(gun[g*2].w<0.5) continue; vec2 d=w-e.xz; float l=length(d);
				if(l>GUN_RANGE||abs(off(atan(d.x,-d.y)-gun[g*2+1].w))>gun[g*2+1].z) continue;
				for(int c5=0;c5<5;c5++){   // a bug may stand anywhere in the cell: middle and corners all have to be covered
					vec2 v=w+(c5==0?vec2(0):vec2((c5&1)==0?0.9:-0.9,c5<3?0.9:-0.9)); vec3 me=vec3(v.x,height(v)+1.4,v.y); bool ok=true; float leaf=0.0; int N=int(l/(l>100.0?2.0:1.0));      // far off, longer steps will do
					for(int k=5;k<N;k++){ vec3 q=mix(e,me,float(k)/float(N)); leaf+=(l>100.0?2.0:1.0)*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||height(q.xz)>q.y){ ok=false; break; } }
					if(ok){ m++; who[g>>5]|=1u<<(g&31); break; }
				}
			}
			// The riflemen's eyes as well: ground is only cover if hardly anyone in the trenches can see a bug there.
			// Every third man looks; one who could also shoot counts double. One man looking down the length of a gully does not make it open ground.
			int eyes=0;
			if(w.y<line_z(w.x)-HOLD_TO+4.0&&w.y>line_z(w.x)-SIGHT) for(int j=int(pc.frame%3u);j<int(cfg2.y)&&eyes<4;j+=3){
				if(man[j].w<1.0) continue; vec3 e=man[j].xyz+vec3(0,1.35,0); float l=distance(w,e.xz); if(l>SIGHT) continue;
				for(int c5=0;c5<5;c5++){
					vec2 v=w+(c5==0?vec2(0):vec2((c5&1)==0?0.9:-0.9,c5<3?0.9:-0.9)); vec3 me=vec3(v.x,height(v)+1.2,v.y); bool ok=true; float leaf=0.0; int N=int(l/(l>100.0?3.0:1.5));
					for(int k=3;k<N;k++){ vec3 q=mix(e,me,float(k)/float(N)); leaf+=(l>100.0?3.0:1.5)*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||height(q.xz)>q.y){ ok=false; break; } }
					if(ok){ eyes+=l<RIFLE?2:1; break; }
				}
			}
			if(eyes>=4) m|=0x40000000u;
			uint tall=0u; vec3 top=vec3(w.x,height(w)+2.5,w.y);      // the same for one twice as tall
			for(int g=0;g<int(cfg2.x);g++){
				vec3 e=gun[g*2].xyz; if(gun[g*2].w<0.5) continue; vec2 d=w-e.xz; float l=length(d); if(l>GUN_RANGE||abs(off(atan(d.x,-d.y)-gun[g*2+1].w))>gun[g*2+1].z) continue;
				bool ok=true; float leaf=0.0; int N=int(l/2.0); for(int k=3;k<N;k++){ vec3 q=mix(e,top,float(k)/float(N)); leaf+=2.0*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||height(q.xz)>q.y){ ok=false; break; } }
				if(ok) tall++;
			}
			if(w.y<line_z(w.x)+8.0&&w.y>line_z(w.x)-RIFLE) for(int j=int(pc.frame%3u);j<int(cfg2.y);j+=3){
				if(man[j].w<1.0) continue; vec3 e=man[j].xyz+vec3(0,1.35,0); float l=distance(w,e.xz); if(l>RIFLE) continue;
				bool ok=true; float leaf=0.0; int N=int(l/1.5); for(int k=3;k<N;k++){ vec3 q=mix(e,top,float(k)/float(N)); leaf+=1.5*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||height(q.xz)>q.y){ ok=false; break; } }
				if(ok){ tall+=100u; break; }
			}
			vis[i+uint(4*GW*GH)]=tall;
			if(abs(w.x)>wide()) m|=0x80000000u;   // the neighbours' guns
			vis[i]=m; vis[i+uint(GW*GH)]=who.x; vis[i+uint(2*GW*GH)]=who.y; vis[i+uint(3*GW*GH)]=who.z; if(pc.time<0.5) phi[i]=1e5; return;
		}
		bool by_fort=at_fort(w,WIRE+3.0); if(abs(w.y-line_z(w.x))<2.0&&!by_fort){ phi[i]=0.0; return; }
		float cost=(by_fort?6.0:0.0)+1.0+min(float(fine[i]),30.0)*0.2+danger(int(i),w), b=1e5;
		for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){
			if(x==0&&y==0) continue; ivec2 q=c+ivec2(x,y); if(q.x<0||q.y<0||q.x>=GW||q.y>=GH) continue;
			b=min(b,phi[ci(q)]+2.0*cost*((x!=0&&y!=0)?1.414:1.0));
		}
		phi[i]=min(b,nook(int(i),w)); return;
	}
	if(pc.mode==14u){ if(i<uint(GW*GH)) vis[i+uint(3*GW*GH)]=floatBitsToUint(phi[i]); return; }      // open ground: what every way costs with nobody there
	if(pc.mode==13u){ // open ground: where the men are, and which cells have one near
		if(i>=uint(MEN)||int(i)>=int(cfg2.y)||man[i].w<=0.0) return; ivec2 c=cell(man[i].xz); vis[ci(c)+2*GW*GH]=pc.frame;
		for(int y=-8;y<=8;y++) for(int x=-8;x<=8;x++) vis[ci(c+ivec2(x,y))+GW*GH]=pc.frame; return;
	}
	if(pc.mode==10u){ if(i<uint(MEN)){ uint t=aim[i]; if(t!=0xffffffffu&&(t&0x3ffffu)>=pc.n){ vec4 b=big[(t&0x3ffffu)-pc.n]; tpos[i]=vec4(b.x,b.y+b.w*0.55-0.85,b.z,2.0); return; } tpos[i]=t==0xffffffffu?vec4(0):vec4(a[t&0x3ffffu].p.xyz+vec3(a[t&0x3ffffu].v.x,0.0,a[t&0x3ffffu].v.z)*0.08,1.0); } return; }
	if(pc.mode==11u){ // the big creatures: who can shoot at which
		if(i>=uint(BIGS)||big[i].w<=0.0) return; vec3 t=big[i].xyz+vec3(0,big[i].w*0.75,0);
		for(int j=0;j<int(cfg2.y);j++){
			if(man[j].w<1.0) continue; vec3 e=muzzle(man[j].xyz,t); float l=distance(e.xz,t.xz), turn=0.0; bool crew=man[j].w>1.5; if(l>(crew?GUN_RANGE:RIFLE)) continue;
			float own=abs(t.x-man[j].x)*(crew?0.5:1.5);
			if(crew){ int k=int(man[j].w)-2; e=gun[k*2].xyz; vec2 d=normalize(t.xz-e.xz); if(abs(off(atan(d.x,-d.y)-gun[k*2+1].w))>gun[k*2+1].z||l<4.0) continue; turn=70.0*(1.0-dot(d,gun[k*2+1].xy)); }
			uint h=pcg(i*131u+uint(j)*7919u+uint(pc.time*1.5)); uint sc=(min(uint((l+own)*(crew?BIG_GUN:BIG_RIFLE)*(0.5+float(h&1023u)/1023.0)*(1.0+turn)*8.0),16382u)<<18u)|(pc.n+i); if(sc>=aim[j]) continue;
			bool ok=true; float leaf=0.0; int N=int(l/1.2)+1; for(int k=1;k<N;k++){ vec3 q=mix(e,t,float(k)/float(N)); leaf+=1.2*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||(distance(q.xz,e.xz)>5.0&&height(q.xz)>q.y)){ ok=false; break; } }
			if(ok) atomicMin(aim[j],sc);
		}
		return;
	}
	if(pc.mode==12u){ // which shots meet a big creature, and how far on
		if(i>=uint(cfg2.z)) return; vec3 o=ray[i].o.xyz, d=ray[i].d.xyz; float fl=length(d.xz); vec2 fd=d.xz/fl; uint m=0xffffffffu;
		for(int b=0;b<BIGS;b++){ if(big[b].w<=0.0) continue; vec2 e=big[b].xz-o.xz; float al=dot(e,fd); if(al<0.0||al>ray[i].o.w||abs(e.x*fd.y-e.y*fd.x)>stout(big[b].w)) continue;
			float t=max(al-stout(big[b].w),0.0)/fl, y=o.y+d.y*t-big[b].y; if(y>-0.1&&y<big[b].w) m=min(m,(uint(t*100.0)<<8u)|uint(b)); }
		bigat[i]=m; return;
	}
	if(i>=pc.n) return;
	Agent g=a[i]; rs=pcg(i*1973u+pc.frame*26699u+7u);
	if(pc.mode==4u){
		if(i<DARTS){ for(uint k=0u;k<16u;k++) dart[i*16u+k]=0.0; dart[i*16u+12u]=-100.0; dart[i*16u+13u]=1.0; }
		g.m=vec4(rnd(),0.0,0.0,rnd()*6.28); g.v=vec4(0); g.h=vec4(-1,0,0,1);  g.p=vec4(0,-100,0,0);
		if(rnd()<pc.prefill) spawn(g,mix(SPAWN_Z,open_()?-220.0:SPAWN_Z+70.0,rnd())); a[i]=g; hide(i); return;
	}
	if(pc.mode==5u){ if(g.p.w!=1.0) return; float t; for(int r=0;r<int(cfg2.z);r++) if(struck(r,g,0.0,t)) atomicMin(best[r],uint(t*100.0)); return; }
	if(pc.mode==9u){ // who can be shot at, by whom
		if(g.p.w!=1.0||(!open_()&&g.p.z<line(g.p.x,0)-GUN_RANGE-8.0)) return;
		for(int j=0;j<int(cfg2.y);j++){
			if(man[j].w<1.0) continue; vec3 t=g.p.xyz+vec3(0,0.9,0), e=muzzle(man[j].xyz,t); float l=distance(e.xz,t.xz), turn=0.0, own=open_()?0.0:abs(t.x-man[j].x)*(man[j].w>1.5?0.5:2.5); bool crew=man[j].w>1.5; if(l>(crew?GUN_RANGE:RIFLE)) continue;
			if(crew){ int k=int(man[j].w)-2; e=gun[k*2].xyz; vec2 d=normalize(t.xz-e.xz); if(abs(off(atan(d.x,-d.y)-gun[k*2+1].w))>gun[k*2+1].z||l<4.0) continue; turn=70.0*(1.0-dot(d,gun[k*2+1].xy)); }   // a gun prefers what is near its barrel already
			uint h=pcg(i*131u+uint(j)*7919u+uint(pc.time*1.5)); uint sc=(min(uint((l+own)*(0.5+float(h&1023u)/1023.0)*(1.0+turn)*8.0),16382u)<<18u)|i; if(sc>=aim[j]) continue;
			bool ok=true; float leaf=0.0; int N=int(l/1.2)+1; for(int k=1;k<N;k++){ vec3 q=mix(e,t,float(k)/float(N)); leaf+=1.2*float(ground_(ci(cell(q.xz)))); if(leaf>LEAF||(distance(q.xz,e.xz)>5.0&&height(q.xz)>q.y)){ ok=false; break; } }
			if(ok) atomicMin(aim[j],sc);
		}
		return;
	}
	if(pc.mode==6u){
		if(g.p.w!=1.0) return; float t;
		for(int r=0;r<int(cfg2.z);r++) if(struck(r,g,ray[r].d.w>0.0?0.7:0.0,t)){
			if(best[r]==0xffffffffu) continue; float b=float(best[r])*0.01, past=t-b; if(past>0.02&&(past>ray[r].d.w||rnd()>0.6)||past<-1.5) continue;
			vec2 d=ray[r].d.xz; g.p.w=2.0; float f=ray[r].d.w>0.0?5.0:2.0; g.v=vec4(d.x*f*(0.6+rnd())+rnd()-0.5,2.0+f*0.5*rnd(),d.y*f*(0.6+rnd())+rnd()-0.5,0.0);
			atomicAdd(why[(ray[r].d.w>0.0?0:1)+(g.h.x>=0.0?4:0)],1u);
			atomicAdd(killed,1u); a[i]=g; return;
		}
		return;
	}
	float dt=pc.dt;
	if(g.p.w==0.0){ if(rnd()<cfg.x) spawn(g,SPAWN_Z+rnd()*6.0); else { a[i]=g; hide(i); return; } }
	float sc=0.9+0.35*g.m.x;
	if(g.p.w==1.0){
		vec2 p=g.p.xz; ivec2 c=cell(p); int k=ci(c); float here=dens(p); bool seen=vis[k]!=0u; float to_line=line_z(p.x)-p.y;
		vec2 grad=vec2(dens(p+vec2(1.5,0))-dens(p-vec2(1.5,0)),dens(p+vec2(0,1.5))-dens(p-vec2(0,1.5)));
		// In range or not: nothing else.
		int q=int(g.h.x);
		if(q>=0){ vec4 A=node[q]; if(A.w<0.5){ float e=(rnd()-0.5)*2.0*SCATTER; g.h=vec4(-1.0,SHOCK*(0.6+0.8*rnd()),sin(e),cos(e)); q=-1; }
			else if(distance(p,A.xy)>A.z*1.08){ vec2 w=g.v.z>1.0?normalize(g.v.xz):vec2(0,1); g.h=vec4(-1.0,0.0,w); q=-1; } }
		else if(g.h.y<=0.0) for(int j=0;j<NODES;j++) if(node[j].w>0.5&&distance(p,node[j].xy)<node[j].z*(0.92+0.08*g.m.x)){ q=j; g.h.x=float(j); break; }      // the first ones hold the ground, so they come first
		vec2 dir; float pace=1.0, press=0.28, room=2.0, state=0.0; bool strike=false, tight=false, gant=g.m.y>0.5, stand=false;
		// Men within reach: a lone bug goes for the nearest; a led one for the man fewest others are on, and for the guns. Whoever has reached a man stays on him.
		int prey=-1; float pd=1e9; bool past=q>=0&&want[q].z>7.5&&going[q/4][q%4]>0.0&&distance(p,want[q].xy)>want[q].w+7.0;      // told to go for one place: does not stop for others on the way
		if(g.h.y<=0.0&&(open_()?vis[k+GW*GH]==pc.frame:p.y>line(p.x,0)-20.0)) for(int j=0;j<int(cfg2.y);j++) if(man[j].w>0.0){
			if(open_()&&abs(man[j].y-g.p.y)>LEDGE) continue;
			float l=distance(p,man[j].xz); if(l>(gant?4.0:past?3.0:cfg.w>0.0&&(q<0||(going[q/4][q%4]>0.0&&want[q].z<0.5))?45.0:16.0)) continue; if(l<1.7) l-=50.0; else if(q>=0) l+=1.2*float(fine[ci(cell(man[j].xz))])-(man[j].w>1.5?6.0:0.0); if(l<pd){ pd=l; prey=j; } }
		if(prey>=0){ vec2 e=man[prey].xz-p; float l=length(e); dir=e/max(l,0.05); press=0.15; strike=l<1.7; if(strike) pace=0.05; }
		else if(q>=0){
			atomicAdd(led[q],1u); state=-1.0; float into=going[q/4][q%4]; vec2 over=vec2(clamp(node[q].x+(fract(g.m.x*71.3)-0.5)*1.9*node[q].z,p.x-38.0,p.x+38.0),0.0); over.y=line_z(over.x); int wish=into>0.0?int(want[q].z):0; bool late=wish==3&&!gant&&fract(g.m.x*191.3)<CHARGE&&abs(p.x-want[q].x)<110.0; if(wish==3) into+=gant?AHEAD:late?-LATER:0.0; float an=fract(g.m.x*71.3)*6.28319;
				if(wish>7){ over=want[q].xy+vec2(cos(an),sin(an))*want[q].w*sqrt(fract(g.m.x*37.7)); if(wish==9) into+=gant?AHEAD:-LATER; }
				else if(wish==1) over=want[q].xy+vec2(cos(an),sin(an))*11.0; else if(wish==2) over=vec2(want[q].x+(fract(g.m.x*71.3)-0.5)*2.0*want[q].w,line_z(want[q].x)); else if(late||(wish==3&&gant&&abs(p.x-want[q].x)<110.0)){ over.x=want[q].x+(fract(g.m.x*71.3)-0.5)*want[q].w*(gant?3.0:2.0); over.y=line_z(over.x); } over-=p; float ol=length(over);
			float from=wish>7?min(distance(node[q].xy,want[q].xy)+40.0,RUSH_FROM):RUSH_FROM; bool rush=into>0.0&&ol<from&&ol>from-7.6*into;   // over the top, fanned out along the trench; the furthest start first, so all arrive together
			ivec2 jc=cell(p+(vec2(g.m.x,fract(g.m.x*57.3))-0.5)*2.4); float h0=phi[ci(jc)]; dir=vec2(0,0.001); tight=!rush&&to_line>-3.0;
			for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ if(x==0&&y==0) continue; float d=h0-phi[ci(jc+ivec2(x,y))]; if(d>0.0&&d<9e4) dir+=normalize(vec2(x,y))*d*d; }
			dir=normalize(dir+vec2(0,1e-4));
			if(!seen&&!rush&&ol<RUSH_FROM&&to_line>HOLD_TO) atomicAdd(waiting[q],1u);
			if(to_line<-3.0&&!(rush&&(wish==1||wish>7))) dir=g.h.zw;
			else if(!rush&&phi[k]>=nook(k,p)-0.5){ pace=0.04; room=5.0; press=0.35; }   // down in cover, no better place free: wait for the others
			else if(seen){ pace=1.12; room=0.35; press=1.5; }        // in the open: apart, and quickly
			else { pace=1.0; room=4.0; }
			if(rush&&(to_line>-3.0||wish==1||wish>7)){ dir=over/max(ol,0.1); if(wish==2) for(int f=0;f<8;f++) if(fort[f].w>0.0){ vec2 e=p-fort[f].xy; float l=length(e); if(l<32.0) dir+=e/max(l,1.0)*(32.0-l)*0.12; } dir=normalize(dir+vec2(0,1e-4)); pace=7.6/(6.0+2.0*g.m.x); room=1.0; press=0.5; }
			g.h.zw=normalize(mix(g.h.zw,vec2(dir.x*0.5,max(dir.y,0.3)),1.0-exp(-1.5*dt)));
		} else if(g.h.y>0.0){
			g.h.y-=dt; atomicAdd(shock,1u); state=-2.0; float e=g.m.x*6.28318+pc.time*(g.m.x-0.5)*9.0; dir=vec2(cos(e),sin(e)); pace=0.1+0.45*step(0.4,fract(pc.time*0.8+g.m.x*31.0));
		} else if(open_()){ // downhill on the map of costs, each a little to its own side
			{
				float an=fract(g.m.x*71.3)*6.28319; vec2 e=vec2(cos(an),sin(an))*ELBOW*sqrt(fract(g.m.x*37.7)); if(uintBitsToFloat(vis[ci(cell(p+e))+4*GW*GH])>3.0||uintBitsToFloat(vis[ci(cell(p+e*0.5))+4*GW*GH])>3.0) e*=0.12;
				ivec2 jc=cell(p+e+(vec2(rnd(),rnd())-0.5)*2.0); float h0=phi[ci(jc)]; dir=g.h.zw*1e-4;
				for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ if(x==0&&y==0) continue; ivec2 o=jc+ivec2(x,y); if(o.x<0||o.y<0||o.x>=GW||o.y>=GH) continue; float d=(h0-phi[ci(o)])/((x!=0&&y!=0)?1.414:1.0); if(d>0.0) dir+=normalize(vec2(x,y))*d*d; }
				dir=normalize(dir); g.h.zw=normalize(mix(g.h.zw,dir,1.0-exp(-4.0*dt))+vec2(1e-5,0)); dir=g.h.zw;
			}
			room=3.0; float rise=height(p+dir)-height(p); pace=rise>0.0?min(1.0/(1.0+0.5*rise),CLIMB/(6.0*max(rise,0.05))):min(1.0,CLIMB*2.5/(6.0*max(-rise,0.05)));
		} else { // on its own: straight on, no steering towards others: that pulled them into single files
			if(p.x*g.h.z>0.0&&abs(p.x)>edge_()-6.0) g.h.z=-g.h.z; g.h.w=max(g.h.w,0.35);
			dir=g.h.zw;
			if(cfg.w>0.0&&gant&&to_line<GUN_RANGE&&to_line>0.0){      // nobody tells it anything any more: it hides, and stays there
				if(!seen){ pace=0.03; room=4.0; } else { float h0=phi[k]; vec2 e=vec2(0,-0.001); for(int y=-1;y<=1;y++) for(int x=-1;x<=1;x++){ float d=h0-phi[ci(c+ivec2(x,y))]; if(d>0.0&&d<9e4) e+=normalize(vec2(x,y)+1e-5)*d*d; } dir=normalize(e); }
				tight=true; }
		}
		if(open_()&&gant&&prey<0){ // stops where it can hit somebody, shoots, and now and then goes on
			g.v.w-=dt; if(g.v.w<=0.0){ bool hit=spit(g.p.xyz,i,vec4(0)); bool on=hit&&rnd()<0.3; g.v.w=hit&&!on?SPIT_EVERY*(0.7+0.6*rnd()):0.7+0.8*rnd(); g.v.y=hit&&!on?0.0:-9.0; }
			stand=g.v.y>=0.0; if(stand){ g.v.y+=dt; pace=0.03; press=0.6; room=2.0; atomicAdd(standing,1u); float turn=off(atan(dir.x,dir.y)-g.m.z); g.m.z+=turn*(1.0-exp(-5.0*dt)); }
		}
		if(!open_()&&gant&&prey<0&&g.h.y<=0.0&&!tight){   // termagants do not run in with the others: they stop where they can see the men, best where few machine guns see them, and shoot
			float own=mix(STAND,STAND_TO,fract(g.m.x*43.7)), z=q>=0&&(int(want[q].z)==1||want[q].z>7.5)&&going[q/4][q%4]>0.0?distance(p,want[q].xy)-(want[q].z>7.5?0.0:12.0):to_line;
			bool sees=(vis[k]&0x40000000u)!=0u; stand=z>2.0&&(g.v.y>=0.0||z<BLIND)&&(sees?z<own||(z<SPIT-6.0&&(vis[k]&127u)<=2u):z<BLIND); if(stand){ pace=0.03; press=0.6; room=2.0; g.v.w-=dt; atomicAdd(standing,1u); g.v.y+=dt; if(g.v.w<=0.0){ bool hit=spit(g.p.xyz,i,q>=0&&going[q/4][q%4]>0.0?want[q]:vec4(0)); g.v.w=hit?SPIT_EVERY*(0.7+0.6*rnd()):0.8; g.v.y=hit?0.0:-0.9; }      // nobody to be hit from here: a few metres further on, then another look
				 float turn=off(atan(dir.x,dir.y)-g.m.z); g.m.z+=turn*(1.0-exp(-5.0*dt)); }
		}
		float wob=sin(pc.time*(0.5+g.m.x)+g.m.x*90.0)*0.25; if(!strike) dir=normalize(dir+vec2(-dir.y,dir.x)*wob+vec2(0,1e-5));
		float ahead=dens(p+dir*2.5), sp=pace*(6.0+2.0*g.m.x)*clamp(1.35-ahead/26.0,0.12,1.0);
		if(!strike&&open_()){ uint fl=flags[k]; sp*=(fl&256u)!=0u?0.45:(fl&512u)!=0u?mix(0.35,1.0,smoothstep(3.0,10.0,here)):1.0; }      // over a trench, or through wire: as below
		else if(!strike) sp*=min(in_trench(p)?0.45:1.0,p.y>line(p.x,2)-45.0?hindered(p,here):1.0);      // climbing through a trench, or wire
		vec2 want=dir*sp-grad*press*smoothstep(room,room+3.0,here);
		float near=0.0; vec2 shove=vec2(0); for(int b=0;b<BIGS;b++) if(big[b].w>0.0){ vec2 e=p-big[b].xz; float l=length(e), r=ROOMY*(0.75+0.5*g.m.x)*(tight?1.0:0.6); if(l<r){ want=mix(want,e/max(l,0.05)*7.0,smoothstep(r,r*0.6,l)*(strike?0.0:1.0)); near=1.0; if(!strike&&l<r*0.62) shove+=e/max(l,0.05)*min(r*0.62-l,9.0*dt); } }
		float wl=length(want); if(wl>8.5) want*=8.5/wl;
		g.v.xz=mix(g.v.xz,want,1.0-exp(-6.0*dt)); vec2 np=p+g.v.xz*dt+shove;
		np.x=clamp(np.x,-edge_()-4.0,edge_()+4.0);
		if(open_()&&cliff(np)&&!cliff(p)){ if(!cliff(vec2(np.x,p.y))) np.y=p.y; else if(!cliff(vec2(p.x,np.y))) np.x=p.x; else np=p; }      // along the foot of a cliff or along its edge, never up it or over
		if(state==-1.0&&near==0.0&&!seen&&tight&&vis[ci(cell(np))]!=0u&&phi[ci(cell(np))]>phi[k]){ if(vis[ci(cell(vec2(np.x,p.y)))]==0u) np.y=p.y; else if(vis[ci(cell(vec2(p.x,np.y)))]==0u) np.x=p.x; else np=p; }   // keeps its head down: not jostled out of cover
		if(strike){ vec2 e=man[prey].xz-p; g.m.z=atan(e.x,e.y); g.v.y+=dt; if(g.v.y>BLOW){ g.v.y=0.0; atomicAdd(blows[prey],1u); } } else if(open_()&&gant){} else if(gant&&g.v.y<0.0&&!stand) g.v.y=min(g.v.y+dt,0.0); else if(!stand) g.v.y=g.m.x*0.5*BLOW;
		float pile=tight||near>0.0?0.0:clamp((here-9.0)*(open_()?0.09:0.16),0.0,3.0)*fract(g.m.x*131.7);   // in cover nobody climbs on the others
		 g.p.y=mix(g.p.y,height(np)+pile,1.0-exp(-10.0*dt)); g.p.xz=np;
		float yaw=atan(g.v.x,g.v.z), dy=mod(yaw-g.m.z+9.42478,6.28319)-3.14159; if(length(g.v.xz)>0.6&&!strike) g.m.z+=dy*(1.0-exp(-7.0*dt));
		g.m.w+=dt*length(g.v.xz)*1.9/sc; bool dead=false; vec3 kick=vec3(0);
		for(int b=0;b<int(cfg2.w);b++){ vec3 d=g.p.xyz-blast[b].xyz; float l=length(d.xz), r=blast[b].w; if(l<r){ dead=true; vec2 o=d.xz/max(l,0.3)*(5.0+rnd()*8.0); kick=vec3(o.x,(1.3-l/r)*(9.0+rnd()*9.0),o.y); } }
		if(dead){ g.p.w=2.0; g.v=vec4(kick,0); atomicAdd(killed,1u); atomicAdd(why[2+(g.h.x>=0.0?4:0)],1u); }
		else if(np.y>END_Z){ g.p.w=0.0; a[i]=g; hide(i); return; }
		else if(np.y>(open_()?PAST:FIGHT_Z)&&p.y<=(open_()?PAST:FIGHT_Z)) atomicAdd(leaked,1u);
		mat3 lean=mat3(1); if(open_()){ vec3 u=normalize(vec3(height(np-vec2(0.7,0))-height(np+vec2(0.7,0)),1.4,height(np-vec2(0,0.7))-height(np+vec2(0,0.7)))); u=normalize(mix(vec3(0,1,0),u,0.85)); vec3 x=normalize(cross(u,vec3(0,0,1))); lean=mat3(x,u,cross(x,u)); }      // on a slope it lies along it
		put(i,g.p.xyz,lean*roty(g.m.z)*mat3(sc,0,0,0,sc,0,0,0,sc),vec4(g.m.w,g.m.x,stand?clamp(g.v.y,0.0,2.0):strike?g.v.y/BLOW:gant?min(state,-1.0):state,gant?2.0:0.0));      // a termagant on the move is below 0 here, led or not: 0 and up means it aims
	} else {
		g.v.w+=dt; float gy=height(g.p.xz);
		if(g.p.w==2.0){ g.v.y-=18.0*dt; g.p.xyz+=g.v.xyz*dt; if(g.p.y<gy+0.15&&g.v.y<0.0){ g.p.y=gy+0.15; g.p.w=3.0; g.v.w=0.0; } }
		float ang=g.p.w==2.0?g.v.w*(4.0+6.0*g.m.x):2.6+g.m.x; vec3 o=g.p.xyz;
		if(g.p.w==3.0){ float life=35.0+15.0*g.m.x; o.y-=smoothstep(life-4.0,life,g.v.w)*1.2*sc; if(g.v.w>life){ g.p.w=0.0; a[i]=g; hide(i); return; } }   // the dead lie long: where they lie tells the story
		put(i,o,roty(g.m.z+g.m.x*3.0)*rotx(ang)*mat3(sc,0,0,0,sc,0,0,0,sc),vec4(g.m.w,g.m.x,gant_(g)?-1.0:0.0,gant_(g)?3.0:1.0));
	}
	a[i]=g;
}
