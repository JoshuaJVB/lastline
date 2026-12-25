shader_type spatial;
uniform sampler2D hm : filter_linear, repeat_disable;
varying vec3 w; varying float mask;
float H(vec2 p){ return textureLod(hm,(p+vec2(450.0,500.0)+0.5)/vec2(900.0,1440.0),0.0).r; }
float h(vec2 p){ ivec2 i=ivec2(round(p)); uint u=uint(i.x)*1597334677u ^ uint(i.y)*3812015801u; u=(u^(u>>15u))*2246822519u; return float((u^(u>>13u))&65535u)/65535.0; }
float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){
	vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; VERTEX.y=H(p.xz); w=vec3(p.x,VERTEX.y,p.z);
	NORMAL=normalize(vec3(H(p.xz-vec2(1,0))-H(p.xz+vec2(1,0)),2.0,H(p.xz-vec2(0,1))-H(p.xz+vec2(0,1))));
}
void fragment(){
	float m=textureLod(hm,(w.xz+vec2(450.0,500.0)+0.5)/vec2(900.0,1440.0),0.0).g;
	vec3 t=textureLod(hm,(w.xz+vec2(450.0,500.0)+0.5)/vec2(900.0,1440.0),0.0).rgb;
	float leaf=0.0; vec2 u=(w.xz+(n(w.xz*0.6)-0.5)*4.0+vec2(450.0,500.0)+0.5)/vec2(900.0,1440.0);
	for(int i=-1;i<=1;i++) for(int j=-1;j<=1;j++) leaf+=max(-textureLod(hm,u+vec2(float(i),float(j))*2.0/vec2(900.0,1440.0),0.0).b,0.0)/9.0;
	float a=n(w.xz*0.05)*0.5+n(w.xz*0.35)*0.3+n(w.xz*2.3)*0.2;
	vec3 c=mix(vec3(0.13,0.105,0.085),vec3(0.27,0.225,0.175),a);
	c=mix(c,mix(vec3(0.17,0.165,0.155),vec3(0.36,0.34,0.31),n(w.xz*1.7)*0.6+n(w.xz*5.0)*0.4),clamp(t.b,0.0,1.0));      // dry river stones
	c=mix(c,vec3(0.075,0.075,0.045)*(0.7+0.6*a),leaf);   // forest floor
	c=mix(c,vec3(0.045,0.036,0.03),clamp(-m,0.0,1.0));
	c=mix(c,vec3(0.23,0.19,0.13)*(0.7+0.5*n(vec2(w.x*2.5,w.z*0.6))),clamp(m,0.0,1.0));
	ALBEDO=c; ROUGHNESS=0.95; SPECULAR=0.12;
}
