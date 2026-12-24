shader_type spatial;
varying vec3 col;
uniform float t;
void vertex(){
	// INSTANCE_CUSTOM: seed, running, heavy, dead
	float s=INSTANCE_CUSTOM.x*40.0, run=INSTANCE_CUSTOM.y;
	VERTEX.y+=abs(sin(t*9.0+s))*0.12*run*(1.0-INSTANCE_CUSTOM.w);
	VERTEX.z+=(COLOR.a-0.5)*2.0*sin(t*9.0+s)*0.5*run;
	VERTEX.x+=sin(t*0.9+s)*0.04*VERTEX.y*(1.0-INSTANCE_CUSTOM.w);
	col=COLOR.rgb*(0.8+0.4*INSTANCE_CUSTOM.x)*mix(1.0,0.4,INSTANCE_CUSTOM.w);
}
void fragment(){ ALBEDO=col; ROUGHNESS=0.85; }
