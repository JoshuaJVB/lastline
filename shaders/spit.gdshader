shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled;
// What the hive's guns throw: a dark wet lump that flies in a low arc. Origin = muzzle, basis.x = muzzle -> where it lands. INSTANCE_CUSTOM: birth, flight time, seed
uniform float t;
varying float k;
void vertex(){
	vec3 a=MODEL_MATRIX[3].xyz, d=MODEL_MATRIX[0].xyz; float q=(t-INSTANCE_CUSTOM.x)/INSTANCE_CUSTOM.y, len=length(d), arc=0.022*len; bool on=q>=0.0&&q<=1.0; q=clamp(q,0.0,1.0);
	vec3 p=a+d*q+vec3(0.0,arc*4.0*q*(1.0-q),0.0), f=normalize(d+vec3(0.0001,arc*4.0*(1.0-2.0*q),0.0)), s=normalize(cross(f,vec3(0.0,1.0,0.0))), u=cross(s,f); float far=length(CAMERA_POSITION_WORLD-p), z=on?max(1.0,far*0.011):0.0;
	k=VERTEX.x+0.5; vec3 v=VERTEX*vec3(1.35,0.15,0.15)*z*(0.85+0.3*INSTANCE_CUSTOM.z); VERTEX=(VIEW_MATRIX*vec4(p+f*v.x+u*v.y+s*v.z,1.0)).xyz; NORMAL=normalize(mat3(VIEW_MATRIX)*(f*NORMAL.x+u*NORMAL.y+s*NORMAL.z));
}
void fragment(){ ALBEDO=mix(vec3(0.010,0.011,0.005),vec3(0.035,0.036,0.015),k); ROUGHNESS=0.6; SPECULAR=0.3; }  // linear light, no shine: it must not read as a tracer
