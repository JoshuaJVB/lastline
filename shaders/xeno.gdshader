shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec3 col;
varying float gloss;
varying vec3 lit;
uniform float tint=1.0;   // test colours for led and shocked bugs
void vertex(){
	// COLOR: r = shell(1)/flesh(0), g = leg swing (-1..1 packed), b = scythe
	float swing=(COLOR.g-0.5)*2.0, alive=1.0-INSTANCE_CUSTOM.w;
	VERTEX.z+=swing*sin(INSTANCE_CUSTOM.x)*0.45*alive*step(VERTEX.y,0.35);
	VERTEX.y+=abs(sin(INSTANCE_CUSTOM.x))*0.10*alive;
	VERTEX.y+=COLOR.b*sin(INSTANCE_CUSTOM.x*0.7+INSTANCE_CUSTOM.y*40.0)*0.25*alive;
	// INSTANCE_CUSTOM.z: attack wind-up 0..1. Rears back, then lunges with the claws.
	// Below zero: -1 led by a synapse creature, -2 in shock.
	float at=max(INSTANCE_CUSTOM.z,0.0), led=step(INSTANCE_CUSTOM.z,-0.5)*step(-1.5,INSTANCE_CUSTOM.z)*alive, shock=step(INSTANCE_CUSTOM.z,-1.5)*alive;
	float rear=smoothstep(0.0,0.6,at)*(1.0-smoothstep(0.78,0.9,at)), hit=smoothstep(0.78,0.95,at);
	VERTEX.z+=(-0.25*rear+0.55*hit)*smoothstep(0.3,1.0,VERTEX.y); VERTEX.y+=rear*0.35*smoothstep(0.0,1.2,VERTEX.z+0.3);
	VERTEX.y+=COLOR.b*(rear*0.5-hit*0.45); VERTEX.z+=COLOR.b*hit*0.35;
	vec3 shell=mix(vec3(0.075,0.014,0.030),vec3(0.035,0.018,0.055),INSTANCE_CUSTOM.y);
	vec3 flesh=mix(vec3(0.17,0.11,0.10),vec3(0.11,0.075,0.085),fract(INSTANCE_CUSTOM.y*7.0));
	col=mix(flesh,shell,COLOR.r); col=mix(col,vec3(0.085,0.055,0.05),COLOR.b);
	col*=mix(1.0,0.45,INSTANCE_CUSTOM.w)*(0.45+0.55*smoothstep(0.0,1.0,VERTEX.y));
	col=mix(col,vec3(0.13,0.025,0.21),tint*led*0.7*COLOR.r); col=mix(col,vec3(0.42,0.38,0.30),tint*shock*0.7);
	lit=vec3(0.26,0.05,0.50)*tint*led*(0.06+0.6*COLOR.b)*smoothstep(0.2,1.3,VERTEX.y);
	gloss=mix(0.8,0.35,COLOR.r);
}
void fragment(){ ALBEDO=col; EMISSION=lit; ROUGHNESS=gloss; SPECULAR=0.2; if(!FRONT_FACING) NORMAL=-NORMAL; }
