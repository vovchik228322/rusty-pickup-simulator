shader_type spatial;
render_mode cull_disabled;
void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float bend = VERTEX.y*VERTEX.y;
	VERTEX.x += bend*(0.39*sin(TIME*1.72+base.x*0.49+base.z*0.20)+0.19*sin(TIME*2.35+base.z*0.62));
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.91;
	SPECULAR = 0.20;
}
