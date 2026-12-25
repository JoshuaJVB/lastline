shader_type spatial;
render_mode cull_disabled;
// Trees and scrub (art/trees.py). UV2.x: how far the wind moves that corner.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic; uniform float cut=0.45; uniform float burnt=0.0;
varying vec3 dir; varying vec3 tint;
void vertex(){
	vec3 o=MODEL_MATRIX[3].xyz; vec3 p=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; float a=fract(sin(dot(floor(o.xz*4.0),vec2(12.9898,78.233)))*43758.5);
	float g=sin(TIME*1.1+o.x*0.06+o.z*0.04+a*2.0)*0.6+sin(TIME*2.7+p.x*0.7+p.z*0.9)*0.4; vec3 move=vec3(g,0.25*g,g*0.5)*UV2.x*0.16;
	VERTEX+=(inverse(MODEL_MATRIX)*vec4(move,0.0)).xyz; dir=normalize(mat3(MODEL_MATRIX)*NORMAL); tint=vec3(0.78+0.44*a,0.80+0.36*a,0.76+0.30*a)*mix(1.0,0.45,burnt);
}
void fragment(){
	vec4 s=texture(skin,UV); vec2 px=UV*1024.0; float lod=max(0.0,0.5*log2(max(dot(dFdx(px),dFdx(px)),dot(dFdy(px),dFdy(px)))));
	ALPHA=UV.x<0.25?1.0:s.a*(1.0+lod*0.28); ALPHA_SCISSOR_THRESHOLD=cut;      // small in the picture they must not thin out
	ALBEDO=s.rgb*tint; NORMAL=normalize((VIEW_MATRIX*vec4(dir,0.0)).xyz); ROUGHNESS=0.95; SPECULAR=0.1;
}
