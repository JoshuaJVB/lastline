shader_type spatial;
// Things that stand still (art/works.py). Colour + gloss, and which way the detailed shape faced.
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic; uniform sampler2D dirs : filter_linear_mipmap_anisotropic;
varying vec3 ax; varying vec3 ay; varying vec3 az; varying float shade; varying float low; uniform float mud=0.0;
void vertex(){
	mat3 m=mat3(MODEL_MATRIX); ax=normalize(m[0]); ay=normalize(m[1]); az=normalize(m[2]);
	vec3 o=MODEL_MATRIX[3].xyz; shade=0.84+0.32*fract(sin(dot(floor(o.xz*4.0),vec2(12.9898,78.233)))*43758.5); low=VERTEX.y;
}
void fragment(){
	vec4 s=texture(skin,UV); vec3 d=texture(dirs,UV).xyz*2.0-1.0; vec3 w=normalize(ax*d.x+ay*d.y+az*d.z);
	ALBEDO=mix(s.rgb*shade,vec3(0.105,0.075,0.05),mud*smoothstep(0.55,0.0,low)*0.55); NORMAL=normalize((VIEW_MATRIX*vec4(w,0.0)).xyz); ROUGHNESS=1.0-0.7*s.a; SPECULAR=0.4;
}
