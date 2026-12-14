shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;

uniform sampler2D rear_view : source_color, filter_linear, repeat_disable;
uniform bool active = false;
uniform float aspect;

void fragment() {
	vec2 q=UV-vec2(0.5);
	vec2 edge=abs(q)*vec2(aspect,1.0)-vec2(aspect*0.5-0.085,0.415);
	float bevel=length(max(edge,vec2(0.0)));
	if(bevel>0.085) discard;
	// Looking back reverses the camera's right axis relative to the driver.
	vec2 uv=vec2(1.0-UV.x,UV.y);
	vec3 image=active ? textureLod(rear_view,uv,0.0).rgb : mix(vec3(0.19,0.25,0.28),vec3(0.56,0.66,0.70),uv.y);
	vec3 silver=image*vec3(0.91,0.96,0.98)+vec3(0.018,0.022,0.025);
	ALBEDO=mix(silver,vec3(0.26,0.32,0.33),smoothstep(0.055,0.085,bevel));
}
