shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 col;
varying float gloss;
void vertex(){
	// COLOR: r = shell(1)/flesh(0), g = leg swing (-1..1 packed), b = scythe
	float swing=(COLOR.g-0.5)*2.0, alive=1.0-INSTANCE_CUSTOM.w;
	VERTEX.z+=swing*sin(INSTANCE_CUSTOM.x)*0.45*alive*step(VERTEX.y,0.35);
	VERTEX.y+=abs(sin(INSTANCE_CUSTOM.x))*0.10*alive;
	VERTEX.y+=COLOR.b*sin(INSTANCE_CUSTOM.x*0.7+INSTANCE_CUSTOM.y*40.0)*0.25*alive;
	vec3 shell=mix(vec3(0.075,0.014,0.030),vec3(0.035,0.018,0.055),INSTANCE_CUSTOM.y);
	vec3 flesh=mix(vec3(0.17,0.11,0.10),vec3(0.11,0.075,0.085),fract(INSTANCE_CUSTOM.y*7.0));
	col=mix(flesh,shell,COLOR.r); col=mix(col,vec3(0.085,0.055,0.05),COLOR.b);
	col*=mix(1.0,0.45,INSTANCE_CUSTOM.w)*(0.45+0.55*smoothstep(0.0,1.0,VERTEX.y));
	gloss=mix(0.8,0.35,COLOR.r);
}
void fragment(){ ALBEDO=col; ROUGHNESS=gloss; SPECULAR=0.2; if(!FRONT_FACING) NORMAL=-NORMAL; }
