shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, skip_vertex_transform, shadows_disabled, fog_disabled;
// A real shot: origin = muzzle, basis.x = muzzle -> where it ended. INSTANCE_CUSTOM: birth, flight time, heavy (2 = the hive's)
uniform float t;
varying vec4 c;
void vertex(){
	vec3 a=MODEL_MATRIX[3].xyz, d=MODEL_MATRIX[0].xyz; float e=t-INSTANCE_CUSTOM.x, len=length(d); bool heavy=INSTANCE_CUSTOM.z>0.5, hive=INSTANCE_CUSTOM.z>1.5; float u0=0.0,u1=1.0,on;
	if(heavy){ float q=e/INSTANCE_CUSTOM.y; u1=clamp(q,0.0,1.0); u0=clamp(q-9.0/max(len,1.0),0.0,1.0); on=step(0.0,e)*step(u0,0.999); }
	else on=step(0.0,e)*step(e,0.09)*(1.0-e/0.12);
	vec3 p=a+d*mix(u0,u1,VERTEX.x); float dist=length(CAMERA_POSITION_WORLD-p);
	p+=normalize(cross(d+vec3(0.0001),CAMERA_POSITION_WORLD-p))*VERTEX.y*max(hive?0.16:(heavy?0.09:0.03),dist*(hive?0.0014:0.0008))*step(0.01,on);
	c=vec4((hive?vec3(0.35,1.0,0.22)*4.0:heavy?vec3(1.0,0.62,0.2)*5.0:vec3(1.0,0.10,0.06)*2.5)*on/(1.0+dist*0.004),1.0);
	VERTEX=(VIEW_MATRIX*vec4(p,1.0)).xyz; NORMAL=vec3(0.0,0.0,1.0);
}
void fragment(){ ALBEDO=c.rgb; }
