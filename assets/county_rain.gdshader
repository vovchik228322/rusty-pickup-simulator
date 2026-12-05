shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float rainfall;
uniform float fall_time;
uniform float daylight = 1.0;
uniform vec3 focus;
uniform vec3 pickup;
uniform float heading;
uniform vec4 roofs[5]; // centre XZ, half extents XZ
varying float strength;
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.rgb;
	vec2 spread = vec2(22.0);
	float height = fract(seed.y-fall_time*(0.78+0.20*seed.x));
	vec2 base = seed.xz*spread+vec2(-1.6,0.42)*height;
	vec2 horizontal = focus.xz+mod(base-focus.xz+spread*0.5,spread)-spread*0.5;
	vec3 centre = vec3(horizontal.x,focus.y-4.0+height*14.0,horizontal.y);
	strength = (1.0-smoothstep(7.5,10.5,length(horizontal-focus.xz)))*rainfall;
	for (int i=0;i<5;i++){
		vec2 d=abs(horizontal-roofs[i].xy);
		if (all(lessThan(d,roofs[i].zw)) && centre.y< (i==4 ? 4.65 : 3.9)){strength=0.0;}
	}
	vec2 rel=horizontal-pickup.xz;
	vec2 cab=vec2(dot(rel,vec2(cos(heading),-sin(heading))),dot(rel,vec2(sin(heading),cos(heading))));
	if(abs(cab.x)<0.91 && cab.y>-0.76 && cab.y<0.72 && centre.y<pickup.y+2.02){strength=0.0;}
	vec3 across=INV_VIEW_MATRIX[0].xyz;
	VERTEX=centre-MODEL_MATRIX[3].xyz+across*VERTEX.x*0.018+vec3(-0.027,0.24,0.008)*VERTEX.y;
}
void fragment() {
	ALBEDO=mix(vec3(0.39,0.49,0.59),vec3(0.78,0.84,0.87),daylight);
	ALPHA=strength*(1.0-abs(2.0*UV.y-1.0))*(0.32+0.30*daylight);
}
