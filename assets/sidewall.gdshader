shader_type spatial;
uniform float tyre_radius = 0.425;
uniform sampler2D stamp : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rubber_grain : repeat_enable, filter_linear_mipmap;
varying vec3 local;
varying vec3 axis;
void vertex() { local=VERTEX; axis=NORMAL; }
void fragment() {
	float radius=length(local.yz)/tyre_radius;
	float around=atan(local.z,local.y)/TAU;
	float band=(radius-0.77)/0.146;
	vec2 uv=vec2(0.5-around*sign(local.x),clamp(1.0-band,0.015,0.985));
	vec2 print=texture(stamp,uv).rg;
	float mask=step(0.0,band)*step(band,1.0)*smoothstep(0.48,0.75,abs(axis.x));
	float rubber=texture(rubber_grain,local.yz*4.8).g;
	ALBEDO=mix(vec3(0.127,0.133,0.13),vec3(0.26,0.255,0.23),mask*print.r)*(0.92+0.13*rubber);
	ALBEDO*=1.0+mask*(print.g-0.5)*0.43;
	ROUGHNESS=mix(0.80,0.66,mask*print.r)+0.05*rubber;
	SPECULAR=0.36;
}
