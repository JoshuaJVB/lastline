#[compute]
#version 450
// Looks only: reads where the swarm is (the picture data horde.glsl writes) and sorts what the camera can see into three lists,
// near, middle and far, each drawn with its own mesh. The simulation never sees any of this.
layout(local_size_x = 64) in;
layout(set=0,binding=0,std430) readonly buffer S { float src[]; };
layout(set=0,binding=1,std430) writeonly buffer A0 { float d0[]; };
layout(set=0,binding=2,std430) writeonly buffer A1 { float d1[]; };
layout(set=0,binding=3,std430) writeonly buffer A2 { float d2[]; };
layout(set=0,binding=4,std430) buffer C0 { uint c0[]; };      // what the card draws: vertices, how many copies, ...
layout(set=0,binding=5,std430) buffer C1 { uint c1[]; };
layout(set=0,binding=6,std430) buffer C2 { uint c2[]; };
layout(set=0,binding=7,std430) readonly buffer P { vec4 plane[6]; vec4 eye; vec4 cfg; };   // eye: xyz, zoom | cfg: near up to, middle up to, places in the first two lists
layout(push_constant,std430) uniform PC { uint mode, n, p0, p1; } pc;
void main(){
	uint i=gl_GlobalInvocationID.x;
	if(pc.mode==0u){ if(i==0u){ c0[1]=0u; c1[1]=0u; c2[1]=0u; } return; }
	if(pc.mode==2u){ if(i==0u){ c0[1]=min(c0[1],uint(cfg.z)); c1[1]=min(c1[1],uint(cfg.w)); } return; }
	if(i>=pc.n) return; uint k=i*16u; vec3 o=vec3(src[k+3u],src[k+7u],src[k+11u]); if(o.y<-60.0) return;
	for(int j=0;j<6;j++) if(dot(plane[j].xyz,o)-plane[j].w>7.0) return;      // 7 m: its shadow may still fall into the picture
	float d=distance(o,eye.xyz)*eye.w; bool dead=src[k+15u]>0.5; if(dead) d*=1.6;
	int l=d<cfg.x?0:(d<cfg.y?1:2); uint at=0u;
	if(l==0){ at=atomicAdd(c0[1],1u); if(at>=uint(cfg.z))l=1; }
	if(l==1){ at=atomicAdd(c1[1],1u); if(at>=uint(cfg.w))l=2; }
	if(l==2) at=atomicAdd(c2[1],1u);
	at*=16u;
	if(l==0) for(uint q=0u;q<16u;q++) d0[at+q]=src[k+q]; else if(l==1) for(uint q=0u;q<16u;q++) d1[at+q]=src[k+q]; else for(uint q=0u;q<16u;q++) d2[at+q]=src[k+q];
}
