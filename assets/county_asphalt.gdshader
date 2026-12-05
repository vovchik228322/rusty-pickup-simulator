shader_type spatial;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D response : repeat_enable, filter_linear_mipmap;
uniform sampler2D repairs : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness = 0.0;
uniform float rainfall = 0.0;
varying vec2 road;
void vertex() { road = VERTEX.xz; }
void fragment() {
	vec3 grit = texture(aggregate, road*0.83).rgb;
	vec3 wear = texture(repairs,road*vec2(0.116,0.063)).rgb;
	float wheels = 1.0-smoothstep(0.16,0.66,abs(abs(abs(road.x)-2.36)-0.87)+(wear.g-0.5)*0.27);
	float edge = smoothstep(3.92,5.08,abs(road.x)+0.4*wear.g);
	float patch = 0.21*wear.g + 0.79;
	vec3 surface = grit*vec3(0.36,0.375,0.39)*patch*(1.0-0.12*wheels);
	ALBEDO = mix(surface,vec3(0.075,0.077,0.078),wear.r*0.77);
	ALBEDO = mix(ALBEDO,grit*vec3(0.45,0.425,0.35),edge*0.70);
	vec3 grain = texture(aggregate_normal,road*0.83).xyz*2.0-1.0;
	vec3 normal = normalize(vec3(0.19*grain.x,1.0,0.19*grain.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	float film=wetness*smoothstep(0.16,0.68,wear.g+0.22*wheels);
	if (film>0.01) {
		vec2 cell=road*3.1;
		float seed=fract(sin(dot(floor(cell),vec2(12.7,51.3)))*1459.3);
		vec2 v=fract(cell)-0.5;
		float phase=fract(TIME*1.35+seed);
		float ring=sin((length(v)-phase*0.55)*58.0)*exp(-25.0*abs(length(v)-phase*0.55))*(1.0-phase);
		vec2 ripple=normalize(v+vec2(0.0001))*ring*rainfall*0.085;
		normal=normalize(mix(normal,vec3(ripple.x,1.0,ripple.y),film));
		NORMAL=normalize((VIEW_MATRIX*vec4(normal,0.0)).xyz);
	}
	ALBEDO*=1.0-0.34*wetness;
	SPECULAR = mix(0.30,0.88,film);
	ROUGHNESS = mix(texture(response,road*0.83).r-0.07*wheels,0.55,wear.r);
	ROUGHNESS=mix(ROUGHNESS,0.19,film);
}
