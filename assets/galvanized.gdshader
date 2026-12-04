shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec4 zinc : source_color = vec4(0.52,0.58,0.56,1.0);
varying vec3 local;
void vertex() { local = VERTEX; }
void fragment() {
	vec2 uv = local.xz;
	float phase = uv.x * 47.0;
	float visible = 1.0-smoothstep(0.8,3.0,fwidth(phase));
	float rib = sin(phase)*visible;
	vec3 wear = texture(patina,uv*vec2(0.57,0.16)).rgb;
	float dirt = smoothstep(0.58,0.73,wear.r)*0.43;
	ALBEDO = zinc.rgb*(0.78+0.22*wear.g+0.095*rib)*mix(vec3(1.0),vec3(0.60,0.50,0.39),dirt);
	METALLIC = 0.69-dirt;
	ROUGHNESS = 0.41+0.17*wear.g+0.17*dirt;
	NORMAL_MAP = normalize(vec3(0.28*cos(phase)*visible,0.02*(wear.g-0.5),1.0))*0.5+0.5;
}
