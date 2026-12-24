shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;
uniform float t;
varying vec4 c;
float h(float n){ return fract(sin(n)*43758.5453); }
void vertex(){
	// Instance: origin = muzzle, basis.x = muzzle->target. INSTANCE_CUSTOM: phase, period, heavy, active
	vec3 a=MODEL_MATRIX[3].xyz, d=MODEL_MATRIX[0].xyz;
	float per=INSTANCE_CUSTOM.y, k=t/per+INSTANCE_CUSTOM.x*17.0, shot=floor(k), f=fract(k)*per;
	float s=shot*0.37+INSTANCE_CUSTOM.x*91.0;
	d+=vec3(h(s)-0.5,(h(s+1.0)-0.5)*0.15,h(s+2.0)-0.5)*length(d)*0.16;
	bool heavy=INSTANCE_CUSTOM.z>0.5;
	float u0=0.0,u1=1.0,on;
	if(heavy){ float q=f/0.14; u0=clamp(q-0.12,0.0,1.0); u1=clamp(q,0.0,1.0); on=step(q,1.1); }
	else on=step(f,0.075)*(1.0-f/0.1);
	on*=INSTANCE_CUSTOM.w;
	vec3 p=a+d*mix(u0,u1,VERTEX.x);
	float dist=length(CAMERA_POSITION_WORLD-p);
	vec3 side=normalize(cross(d+vec3(0.0001),CAMERA_POSITION_WORLD-p));
	p+=side*VERTEX.y*max(heavy?0.10:0.035,dist*0.0009)*step(0.01,on);
	c=vec4((heavy?vec3(1.0,0.62,0.2)*5.0:vec3(1.0,0.10,0.06)*3.5)*on/(1.0+dist*0.004),1.0);
	VERTEX=(VIEW_MATRIX*vec4(p,1.0)).xyz; NORMAL=vec3(0.0,0.0,1.0);
}
void fragment(){ ALBEDO=c.rgb; }
