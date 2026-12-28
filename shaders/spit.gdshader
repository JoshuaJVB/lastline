shader_type spatial;
render_mode cull_back, skip_vertex_transform, shadows_disabled;
// What the hive's guns throw: a wet lump, lit but not glowing, that flies in a low arc. Origin = muzzle, basis.x = muzzle -> where it lands. INSTANCE_CUSTOM: birth, flight time, seed, how much smaller (the drops that trail behind the lump)
uniform float t; uniform float thin=1e9; uniform int look=2;  // 2 bile: the user's pick, 2026-12-25. Others, for comparing: 0 near black, 1 bone, 3 raw flesh
varying float k;
void vertex(){
	vec3 a=MODEL_MATRIX[3].xyz, d=MODEL_MATRIX[0].xyz; float q=(t-INSTANCE_CUSTOM.x)/INSTANCE_CUSTOM.y, len=length(d), arc=0.022*len; bool on=q>=0.0&&q<=1.0; q=clamp(q,0.0,1.0);
	vec3 p=a+d*q+vec3(0.0,arc*4.0*q*(1.0-q),0.0), f=normalize(d+vec3(0.0001,arc*4.0*(1.0-2.0*q),0.0)), s=normalize(cross(f,vec3(0.0,1.0,0.0))), u=cross(s,f); float far=length(CAMERA_POSITION_WORLD-p); far=min(far,sqrt(far*thin)); float z=on?max(1.0,far*(look==0?0.011:0.034)):0.0; if(look==0&&INSTANCE_CUSTOM.w>0.0) z=0.0; z*=1.0-INSTANCE_CUSTOM.w;
	k=VERTEX.x+0.5; vec3 v=VERTEX*(look==0?vec3(1.35,0.15,0.15):vec3(0.80,0.20,0.20))*z*(0.85+0.3*INSTANCE_CUSTOM.z); VERTEX=(VIEW_MATRIX*vec4(p+f*v.x+u*v.y+s*v.z,1.0)).xyz; NORMAL=normalize(mat3(VIEW_MATRIX)*(f*NORMAL.x+u*NORMAL.y+s*NORMAL.z));
}
void fragment(){ ALBEDO=mix(vec3(0.010,0.011,0.005),vec3(0.035,0.036,0.015),k); ROUGHNESS=0.6; SPECULAR=0.3;
	if(look==1) ALBEDO=mix(vec3(0.20,0.13,0.08),vec3(0.62,0.50,0.32),k); if(look==2) ALBEDO=mix(vec3(0.10,0.12,0.02),vec3(0.40,0.46,0.07),k); if(look==3) ALBEDO=mix(vec3(0.16,0.03,0.05),vec3(0.60,0.17,0.17),k); }  // linear light, no shine: it must not read as a tracer
