shader_type spatial;
varying vec3 world_pos;
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = world_pos.xz;
	float wind = sin(p.x * 2.2 + p.y * 0.9 + TIME * 1.8);
	float ripple = sin(p.y * 4.7 - 0.8 * p.x + 0.6 * wind + TIME * 2.7);
	vec3 normal_world = normalize(vec3(0.055 * wind, 1.0, 0.038 * ripple));
	NORMAL = normalize((VIEW_MATRIX * vec4(normal_world, 0.0)).xyz);
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(vec3(0.045,0.135,0.135),vec3(0.28,0.44,0.45),edge);
	ROUGHNESS = 0.20 + 0.035 * ripple;
	SPECULAR = 0.83;
}
