shader_type spatial;
// Ground of the cliff wall. The colours of the front's own ground (shaders/land.gdshader), and rock wherever it is too steep for earth to lie.
uniform sampler2D hm : filter_linear, repeat_disable;
uniform sampler2D marks : filter_linear, repeat_disable;   // sky seen, river stones, earth washed in (over a half) or away
uniform sampler2DArray skin : filter_linear_mipmap_anisotropic, repeat_enable;      // the front's own pictures (art/ground.py): 0 mud 1 river bed 2 broken earth; colour round a grey, height
uniform sampler2DArray dirs : filter_linear_mipmap_anisotropic, repeat_enable;      // slope x, slope z, how open, gloss
varying vec3 w;
const vec2 SIZE=vec2(900.0,1440.0);
vec2 uv(vec2 p){ return (p+vec2(450.0,500.0)+0.5)/SIZE; }
float H(vec2 p){ return textureLod(hm,uv(p),0.0).r; }
float h(vec2 p){ ivec2 i=ivec2(round(p)); uint u=uint(i.x)*1597334677u ^ uint(i.y)*3812015801u; u=(u^(u>>15u))*2246822519u; return float((u^(u>>13u))&65535u)/65535.0; }
float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
float n3(vec3 p,vec3 b){ return n(p.zy)*b.x+n(p.xz)*b.y+n(p.xy)*b.z; }
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y=H(p.xz); w=vec3(p.x,VERTEX.y,p.z);
	NORMAL=normalize(vec3(H(p.xz-vec2(1,0))-H(p.xz+vec2(1,0)),2.0,H(p.xz-vec2(0,1))-H(p.xz+vec2(0,1))));
}
void fragment(){
	vec4 t=textureLod(marks,uv(w.xz+(n(w.xz*0.9)-0.5)*1.2),0.0); vec2 e=vec2(1.0,0.0); float far=length(VERTEX), away=smoothstep(90.0,420.0,far);
	vec3 g=normalize(vec3(H(w.xz-e.xy)-H(w.xz+e.xy),2.0,H(w.xz-e.yx)-H(w.xz+e.yx)));
	float big=n(w.xz*0.017)*0.6+n(w.xz*0.045+9.0)*0.4, mid=n(w.xz*0.23+3.0), fine=n(w.xz*1.3);
	// open ground: pale dust, darker crusted patches, what grass is left
	vec2 u=w.xz/5.0; vec4 c=texture(skin,vec3(u,0.0)), d=texture(dirs,vec3(u,0.0)); vec3 far_c=vec3(0.535);
	c.rgb=mix(c.rgb,far_c,away*0.85)*texture(skin,vec3(mat2(vec2(0.24,0.17),vec2(-0.17,0.24))*u,0.0)).rgb*1.9;
	float dust=smoothstep(0.25,0.75,big*0.65+mid*0.25+fine*0.10); vec3 a=c.rgb*mix(vec3(0.200,0.170,0.143),vec3(0.450,0.395,0.325),dust);
	float grass=smoothstep(0.50,0.68,n(w.xz*0.022+40.0)*0.6+n(w.xz*0.09+17.0)*0.25+mid*0.15)*smoothstep(0.86,0.96,g.y); a=mix(a,c.rgb*vec3(0.235,0.225,0.140)*(0.8+0.4*fine),grass*0.75);
	a=mix(a,c.rgb*vec3(0.52,0.455,0.36),smoothstep(0.52,0.95,t.b+(mid-0.5)*0.2)*0.5);      // earth washed in: paler and even
	vec2 s=(d.xy-0.5)*2.0; float open=d.z;
	// stones: in the river, and wherever it is steep but not sheer
	float loose=smoothstep(0.935,0.80,g.y+(mid-0.5)*0.10+(fine-0.5)*0.05), river=t.g; float k=clamp(max(river,loose),0.0,1.0); vec2 us=w.xz/mix(6.5,5.0,river); vec4 q=texture(skin,vec3(us,1.0)), qd=texture(dirs,vec3(us,1.0));
	q.rgb=mix(q.rgb,vec3(0.50),away*0.8); k=smoothstep(0.15,0.85,k+(q.a-c.a)*0.6*(1.0-abs(2.0*k-1.0)));
	a=mix(a,q.rgb*mix(vec3(0.40,0.33,0.255)*(0.75+0.5*mid),vec3(0.50,0.48,0.44),river),k); s=mix(s,(qd.xy-0.5)*2.0,k); open=mix(open,qd.z,k);
	vec3 nn=normalize(g+(normalize(vec3(g.y,-g.x,0.0))*s.x+normalize(vec3(0.0,-g.z,g.y))*s.y)*1.0*(1.0-0.7*away));
	// dug earth: dark and broken, over whatever was there; no rock where men have dug
	float dug=smoothstep(0.15,0.75,t.a+(fine-0.5)*0.25); if(dug>0.004){ vec4 m=texture(skin,vec3(w.xz/3.5,2.0)), md=texture(dirs,vec3(w.xz/3.5,2.0)); a=mix(a,mix(m.rgb,far_c,away*0.8)*mix(vec3(0.27,0.215,0.165),vec3(0.13,0.105,0.085),smoothstep(0.7,1.0,t.a)),dug); open=mix(open,md.z,dug); }
	// rock: laid on from the side. Beds one over the other, hard ones stand out and are paler, soft ones lie back in the shade; joints down through them
	float rock=smoothstep(0.80,0.66,g.y+(mid-0.5)*0.12)*(1.0-dug);
	if(rock>0.004){
		vec3 b=pow(abs(g),vec3(4.0)); b.y*=0.35; b/=b.x+b.y+b.z; float y=w.y+2.2*n(w.xz*0.03)+0.8*n(w.xz*0.35); float along=abs(g.x)>abs(g.z)?w.z:w.x; vec2 up=vec2(0.0,1.0);
		vec4 r=texture(skin,vec3(w.zy/7.0,2.0))*b.x+texture(skin,vec3(w.xy/7.0,2.0))*b.z+texture(skin,vec3(w.xz/7.0,2.0))*b.y; vec4 rd=texture(dirs,vec3(w.zy/7.0,2.0))*b.x+texture(dirs,vec3(w.xy/7.0,2.0))*b.z+texture(dirs,vec3(w.xz/7.0,2.0))*b.y;
		r.rgb=mix(r.rgb,far_c,away*0.5); float bed=n(vec2(y*0.42,3.0))*0.6+n(vec2(y*1.5,9.0))*0.4; float hard=smoothstep(0.38,0.62,bed); float seam=smoothstep(0.10,0.0,abs(fract(y*0.31+0.2*n(vec2(y*0.31,1.0)))-0.5)-0.02);
		vec3 rc=r.rgb*mix(vec3(0.270,0.210,0.163),vec3(0.450,0.368,0.280),hard*(0.45+0.8*n(vec2(along*0.05,y*0.25))))*(0.72+0.56*n(vec2(along*0.35,w.y*0.035)))*(1.0-0.45*seam*n(vec2(along*0.09,y*0.4+4.0))); rc=mix(rc,rc*vec3(0.62,0.60,0.60),smoothstep(0.55,0.8,n(vec2(along*0.13+5.0,w.y*0.02)))*0.8);
		float slope=n(vec2((y+0.35)*0.42,3.0))-n(vec2((y-0.35)*0.42,3.0)); vec2 rs=(rd.xy-0.5)*2.0*0.9; vec3 rn=normalize(g+vec3(b.z*rs.x,rs.y-slope*1.2,b.x*rs.x)*(1.0-0.5*away));
		a=mix(a,rc,rock); nn=normalize(mix(nn,rn,rock)); open=mix(open,rd.z,rock);
	}
	NORMAL=normalize((VIEW_MATRIX*vec4(nn,0.0)).xyz);
	ALBEDO=a*mix(0.55,1.12,open)*mix(0.60,1.0,smoothstep(0.45,0.95,t.r)); AO=mix(0.35,1.0,t.r)*mix(0.6,1.0,open); ROUGHNESS=0.95; SPECULAR=0.12;
}
