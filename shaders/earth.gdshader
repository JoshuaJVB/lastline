shader_type spatial;
// The ground as land.gdshader draws it (same heights, same places for stones, dug earth and forest floor), with the textures of art/ground.py on it.
uniform sampler2D hm : filter_linear, repeat_disable;       // r height, g <0 dug, >0 thrown up, b >0 river stones, <0 forest floor
uniform sampler2D halo : filter_linear, repeat_disable;     // r the dug earth blurred: what flies out of holes lies round them
uniform sampler2DArray skin : filter_linear_mipmap_anisotropic, repeat_enable;      // 0 mud 1 river bed 2 dug earth 3 forest floor; colour round a grey, height
uniform sampler2DArray dirs : filter_linear_mipmap_anisotropic, repeat_enable;      // slope x, slope z, how open, gloss
varying vec3 w; varying vec3 up;
const vec2 SIZE=vec2(900.0,1440.0);
float H(vec2 p){ return textureLod(hm,(p+vec2(450.0,500.0)+0.5)/SIZE,0.0).r; }
float h(vec2 p){ ivec2 i=ivec2(round(p)); uint u=uint(i.x)*1597334677u ^ uint(i.y)*3812015801u; u=(u^(u>>15u))*2246822519u; return float((u^(u>>13u))&65535u)/65535.0; }
float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y=H(p.xz); w=vec3(p.x,VERTEX.y,p.z);
	NORMAL=normalize(vec3(H(p.xz-vec2(1,0))-H(p.xz+vec2(1,0)),2.0,H(p.xz-vec2(0,1))-H(p.xz+vec2(0,1)))); up=NORMAL;
}
void fragment(){
	vec2 q=(w.xz+vec2(450.0,500.0)+0.5)/SIZE; float wob=n(w.xz*0.9)-0.5;
	float mid0=n(w.xz*0.4+11.0); vec3 t=textureLod(hm,q+vec2(wob,n(w.zx*0.9+7.0)-0.5)*1.6/SIZE,0.0).rgb; vec2 wq=q+vec2(wob,mid0-0.5)*5.0/SIZE; float leafy=0.0; for(int i=0;i<5;i++){ float an=float(i)*1.2566; leafy+=max(-textureLod(hm,wq+vec2(cos(an),sin(an))*2.6/SIZE,0.0).b,0.0)*0.2; } float halo_=textureLod(halo,q,0.0).r;
	float big=n(w.xz*0.045), mid=n(w.xz*0.23+3.0); vec3 g=normalize(up); float steep=smoothstep(0.90,0.72,g.y);
	// on steep sides the picture is laid on from the side, not from above
	vec2 u=w.xz/5.0; bool side=g.y<0.70; if(side) u=vec2(abs(g.x)>abs(g.z)?w.z:w.x,w.y)/5.0;
	vec2 dx=dFdx(w.xz)/5.0, dy=dFdy(w.xz)/5.0; if(side){ dx*=1.4; dy*=1.4; }
	float dug=clamp(max(clamp(-t.g*1.25,0.0,1.0),steep*0.75),0.0,1.0), leaf=clamp(leafy,0.0,1.0), bed=clamp(t.b,0.0,1.0);
	vec4 c=textureGrad(skin,vec3(u,0.0),dx,dy); vec4 d=textureGrad(dirs,vec3(u,0.0),dx,dy);
	float away=smoothstep(70.0,300.0,length(VERTEX)); c.rgb=mix(c.rgb,vec3(0.535),away*0.85);      // from far off no pattern, only the large patches
	vec4 c2=texture(skin,vec3(mat2(vec2(0.24,0.17),vec2(-0.17,0.24))*u,0.0)); c.rgb*=c2.rgb*1.9;      // the same again much larger, so that nobody sees it repeat
	float dust=big*0.55+mid*0.30+n(w.xz*2.1)*0.15; vec3 a=c.rgb*mix(vec3(0.165,0.146,0.128),vec3(0.450,0.405,0.352),dust);
	float grass=smoothstep(0.52,0.72,n(w.xz*0.035+40.0)*0.7+mid*0.3)*(1.0-smoothstep(0.05,0.35,halo_)); a=mix(a,c.rgb*vec3(0.270,0.270,0.165),grass*0.55*smoothstep(0.35,0.7,c.a+0.3*wob));      // what grass is left, dead
	a*=1.0-0.42*smoothstep(0.03,0.45,halo_);
	vec2 s=(d.xy-0.5)*2.0; float open=d.z, gloss=d.w;
	#define LAY(layer,amount) { float k=amount; if(k>0.004){ vec4 e=textureGrad(skin,vec3(u,layer),dx,dy); vec4 f=textureGrad(dirs,vec3(u,layer),dx,dy); k=smoothstep(0.10,0.90,k+(e.a-c.a)*0.7*(1.0-abs(2.0*k-1.0))); lay=e; ld=f; lk=k; } else lk=0.0; }
	vec4 lay=vec4(0.0), ld=vec4(0.5); float lk;
	LAY(3.0,leaf) a=mix(a,lay.rgb*vec3(0.300,0.325,0.300)*(0.65+0.6*mid),lk); s=mix(s,(ld.xy-0.5)*2.0,lk); open=mix(open,ld.z,lk); gloss=mix(gloss,ld.w,lk);
	LAY(1.0,bed) a=mix(a,lay.rgb*lay.rgb*vec3(0.66,0.65,0.62),lk); s=mix(s,(ld.xy-0.5)*2.0,lk); open=mix(open,ld.z,lk); gloss=mix(gloss,ld.w,lk);
	LAY(2.0,dug) a=mix(a,lay.rgb*mix(vec3(0.205,0.172,0.143),vec3(0.100,0.083,0.069),smoothstep(0.35,0.95,-t.g)),lk); s=mix(s,(ld.xy-0.5)*2.0,lk); open=mix(open,ld.z,lk); gloss=mix(gloss,ld.w,lk);
	a=mix(a,a*vec3(0.86,0.80,0.70),clamp(t.g,0.0,1.0)*0.6);      // thrown up in front of the trenches
	float wet=smoothstep(0.86,1.02,-t.g+0.10*wob-0.12*(c.a-0.5))*smoothstep(0.93,0.985,g.y);      // damp in the bottom of the deep holes
	a*=1.0-0.45*wet; s*=1.0-0.8*away;
	vec3 x=side?(abs(g.x)>abs(g.z)?vec3(0,0,1):vec3(1,0,0)):normalize(vec3(g.y,-g.x,0.0)); vec3 z=side?vec3(0,1,0):normalize(vec3(0.0,-g.z,g.y));
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(g+(x*s.x+z*s.y)*1.15),0.0)).xyz);
	ALBEDO=a*mix(0.45,1.18,open); AO=mix(0.5,1.0,open); ROUGHNESS=0.97-0.5*gloss-0.25*wet; SPECULAR=0.15;
}
