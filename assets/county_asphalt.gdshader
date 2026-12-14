shader_type spatial;
uniform sampler2D aggregate : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D aggregate_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D response : repeat_enable, filter_linear_mipmap;
uniform sampler2D repairs : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float wetness = 0.0;

uniform float ring;
uniform float west;
uniform float pier;
varying vec2 position;
void vertex() { position = VERTEX.xz; }
void fragment() {
	float radial = length(position)-ring;
	bool orbit = abs(radial)<5.03;
	bool branch = position.x < -5.0;
	vec2 road = branch ? vec2(position.y-west,position.x) : position;
	if (orbit) road=vec2(radial,atan(position.x,-position.y)*ring);
	bool junction = orbit ? (abs(position.x)<6.0 || (position.x<0.0 && abs(position.y-west)<6.0)
		|| (position.x>0.0 && abs(position.y-pier)<5.0)) : abs(position.x)<=5.0 && (abs(position.y-west)<6.0 || abs(position.y-pier)<5.0);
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
	float shoulder = smoothstep(3.92,4.96,abs(road.x)+(wear.g-0.48)*0.9);
	float slush = clamp(shoulder+wetness*(0.05+0.20*wear.g)*(1.0-wheels),0.0,1.0);
	ALBEDO = mix(ALBEDO,vec3(0.67,0.75,0.79)*(0.80+0.21*wear.g),slush);
	// Keep the centre line continuous across the seam of the loop.
	float along = orbit ? road.y*284.0/(TAU*ring) : road.y/16.0;
	float aa = clamp(fwidth(road.x),0.012,0.16);
	float dash = (1.0-smoothstep(0.06,0.06+aa,abs(road.x)))*step(0.34,abs(fract(along)-0.5));
	float stripe = 1.0-smoothstep(0.045,0.045+aa,abs(abs(road.x)-4.52));
	if (!junction) {
		ALBEDO=mix(ALBEDO,vec3(0.75,0.54,0.22),dash*patch);
		ALBEDO=mix(ALBEDO,vec3(0.65,0.65,0.54),stripe*patch);
	}
	float damp = wetness*wheels;
	SPECULAR = mix(0.31,0.51,damp);
	ROUGHNESS = mix(texture(response,road*0.83).r,0.47,damp);
}
