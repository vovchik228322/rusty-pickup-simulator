shader_type spatial;
uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grain : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D mottling : repeat_enable, filter_linear_mipmap;
uniform float half_length;
varying vec2 local;
void vertex() { local=VERTEX.xz; }
void fragment() {
	vec2 uv=local*0.56;
	float clumps=texture(mottling,local*0.20).r;
	float margin=min(3.30-abs(local.y),half_length-abs(local.x));
	if (margin<0.24+0.52*clumps) {
		discard;
	}
	float track=1.0-smoothstep(0.27,0.64,abs(abs(local.y-0.18*sin(local.x*0.30))-0.88)+0.10*clumps);
	vec3 stones=texture(gravel,uv).rgb;
	ALBEDO=stones*mix(vec3(0.85,0.80,0.72),vec3(0.58,0.57,0.52),track);
	ALBEDO=mix(ALBEDO,vec3(0.64,0.72,0.75),(1.0-track)*(0.45+0.48*clumps));
	NORMAL_MAP=texture(grain,uv).rgb;
	NORMAL_MAP_DEPTH=0.48;
	ROUGHNESS=0.91-track*0.10;
}
