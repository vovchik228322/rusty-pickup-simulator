shader_type spatial;
render_mode cull_disabled, depth_draw_never;
void fragment() {
	float x = abs(UV.x*2.0-1.0);
	float stamp = fract(3.0*UV.y-x*0.64);
	float tread = smoothstep(0.13,0.23,stamp)*(1.0-smoothstep(0.6,0.72,stamp));
	float edge = smoothstep(0.69,0.86,x);
	ALBEDO = mix(vec3(0.22,0.33,0.43)+0.15*tread, vec3(0.98),edge);
	ROUGHNESS = 0.88;
	ALPHA = (1.0-smoothstep(0.8,1.0,x))*(0.73-0.18*tread);
}
