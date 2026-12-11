shader_type spatial;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D moss : source_color, repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying vec3 world_normal;
void vertex() {
	at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	world_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment() {
	vec3 n=normalize(world_normal);
	vec3 w=pow(abs(n),vec3(4.0));
	w/=dot(w,vec3(1));
	vec3 p=at*0.68;
	vec3 grain=texture(stone,p.zy).rgb*w.x+texture(stone,p.xz).rgb*w.y+texture(stone,p.xy).rgb*w.z;
	vec2 nx=texture(relief,p.zy).xy*2.0-1.0;
	vec2 ny=texture(relief,p.xz).xy*2.0-1.0;
	vec2 nz=texture(relief,p.xy).xy*2.0-1.0;
	vec3 bump=w.x*vec3(0,nx.y,nx.x)+w.y*vec3(ny.x,0,ny.y)+w.z*vec3(nz.x,nz.y,0);
	float stain=texture(stone,at.xz*0.092+vec2(0.64,0.27)).g;
	float cover=smoothstep(0.98,1.26,n.y+stain*0.80);
	vec3 lichen=texture(moss,at.xz*1.6).rgb*vec3(0.69,0.68,0.59);
	ALBEDO=mix(grain*(0.68+0.29*stain),mix(lichen,vec3(0.74,0.82,0.86),0.94),cover*0.91);
	NORMAL=normalize((VIEW_MATRIX*vec4(normalize(n+0.37*(bump-n*dot(n,bump))),0)).xyz);
	ROUGHNESS=mix(0.78,0.95,cover);
	SPECULAR=0.28;
}
