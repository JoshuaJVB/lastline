shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled;
uniform float t; uniform int look=0;  // of the hive's bursts, as in spit.gdshader
varying vec4 d; varying vec2 q;
float h(vec2 p){ return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float n(vec2 p){ vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f); return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y); }
void vertex(){
	// INSTANCE_CUSTOM: birth, size, seed (2 and more: the hive's, wet and dark, no fire), life (life > 100 = standing smoke column)
	float age=(t-INSTANCE_CUSTOM.x)/INSTANCE_CUSTOM.w; bool col=INSTANCE_CUSTOM.w>100.0;
	d=vec4(age,INSTANCE_CUSTOM.z,col?1.0:0.0,INSTANCE_CUSTOM.w); q=VERTEX.xy;
	float s=INSTANCE_CUSTOM.y*(col?1.0:0.45+0.9*sqrt(clamp(age,0.0,1.0)));
	if(age<0.0||age>1.0) s=0.0;
	vec3 o=MODEL_MATRIX[3].xyz, r=normalize(INV_VIEW_MATRIX[0].xyz);
	vec3 up=col?vec3(0,1,0):normalize(mix(INV_VIEW_MATRIX[1].xyz,vec3(0,1,0),0.6));
	vec3 p=o+r*VERTEX.x*s*(col?0.35:1.0)+up*(VERTEX.y+(col?1.0:0.55))*s;
	VERTEX=(VIEW_MATRIX*vec4(p,1.0)).xyz; NORMAL=vec3(0,0,1);
}
void fragment(){
	vec2 p=q; float e=d.x*d.w;
	if(d.z>0.5){
		float y=p.y*0.5+0.5; p.x+=(n(vec2(y*3.0-t*0.05,d.y*9.0))-0.5)*0.7*y;
		float w=0.16+0.75*y, f=n(vec2(p.x*4.0+d.y*50.0,y*7.0-t*0.22))*0.6+n(vec2(p.x*9.0,y*16.0-t*0.4))*0.4;
		ALPHA=smoothstep(w,w*0.3,abs(p.x))*smoothstep(0.25,0.7,f)*(1.0-smoothstep(0.55,1.0,y))*0.75;
		ALBEDO=mix(vec3(0.9,0.28,0.06),vec3(0.035,0.03,0.03),smoothstep(0.0,0.10,y+f*0.04));
	} else {
		float f=n(p*3.0+d.y*70.0)*0.6+n(p*7.0+d.y*33.0-vec2(0,e))*0.4;
		float r=length(p*vec2(1.25,0.95)); float m=smoothstep(1.0,0.35,r+(1.0-f)*0.55);
		float hot=smoothstep(0.28,0.0,e)+smoothstep(0.6,0.1,e)*f*0.5;
		ALBEDO=mix(mix(vec3(0.05,0.04,0.035),vec3(0.13,0.10,0.08),f),vec3(6.0,2.4,0.6),clamp(hot*smoothstep(0.9,0.2,r),0.0,1.0));
		if(d.y>=2.0) { ALBEDO=mix(vec3(0.004,0.0035,0.003),look==1?vec3(0.16,0.12,0.075):look==2?vec3(0.085,0.10,0.018):look==3?vec3(0.13,0.03,0.035):vec3(0.018,0.016,0.011),f); m*=smoothstep(0.30,0.62,f); }  // linear light: these are near black on screen
		ALPHA=clamp(m*(1.0-smoothstep(0.35,1.0,d.x)),0.0,1.0);
	}
}
