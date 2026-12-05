shader_type spatial;
uniform float storm = 0.0;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = world_pos.xz;
	float wind = sin(p.x * 2.2 + p.y * 0.9 + TIME * 1.8);
	float ripple = sin(p.y * 4.7 - 0.8 * p.x + 0.6 * wind + TIME * 2.7);
	float swell = sin(dot(p,vec2(0.34,-0.23)) + TIME * 1.2);
	float gust = 0.5 + 0.5*sin(dot(p,vec2(0.13,0.27)) + TIME*0.46);
	float chop = sin(dot(p,vec2(6.7,3.8))+1.4*wind-TIME*4.3);
	vec2 slope = vec2(0.055*wind+0.026*swell,0.038*ripple-0.017*swell);
	slope += storm*vec2(0.07*wind+0.07*gust*chop,0.08*ripple);
	vec3 normal_world = normalize(vec3(slope.x,1.0,slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.045,0.135,0.135),mix(vec3(0.28,0.44,0.45),vec3(0.24,0.31,0.32),storm),edge);
	ROUGHNESS = 0.20 + 0.035 * ripple + 0.09 * storm;
	SPECULAR = 0.83;
}
