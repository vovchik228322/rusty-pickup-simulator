shader_type spatial;
uniform sampler2D finish : repeat_disable, filter_linear_mipmap;
uniform sampler2D concrete : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
	vec2 uv=local.xz;
	vec3 marks=texture(finish,uv/vec2(13.0,14.0)+0.5).rgb;
	vec3 dust=texture(concrete,uv*0.52).rgb;
	vec3 slab=mix(vec3(0.17,0.18,0.17),dust*vec3(0.69,0.70,0.68),0.62);
	slab*=1.0-marks.r*0.43;
	slab=mix(slab,vec3(0.049,0.040,0.028),marks.g*0.87);
	ALBEDO=slab*(1.0-marks.b*0.65);
	vec3 micro=texture(grain,uv*0.64).rgb*2.0-1.0;
	vec3 normal=normalize(vec3(micro.x*0.15*(1.0-marks.g),1.0,micro.y*0.15));
	NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	ROUGHNESS=mix(0.91,0.26,marks.g);
	SPECULAR=mix(0.27,0.63,marks.g);
}
