shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float snowfall;
uniform float fall_time;
uniform float daylight = 1.0;
uniform vec3 focus;
uniform vec3 pickup;
uniform float heading;
uniform vec4 roofs[6];
varying float strength;
varying float shape;
void vertex() {
	vec3 seed = INSTANCE_CUSTOM.rgb;
	float t = fall_time;
	float flutter = sin(seed.z * 57.0 + t * 1.17);
	vec3 span = vec3(24.0, 12.0, 24.0);
	vec3 drift = vec3(t * (0.32 + seed.z * 0.25) + flutter * 0.25,
		-t * (0.66 + seed.x * 0.65), sin(t * 0.8 + seed.x * 41.0) * 0.34);
	vec3 centre = focus + mod(seed * span + drift - focus + span * 0.5, span) - span * 0.5;
	float distance_to_eye = length(centre - focus);
	strength = snowfall * smoothstep(0.35, 0.9, distance_to_eye) * (1.0 - smoothstep(8.0, 11.6, distance_to_eye));
	for (int i=0; i<6; i++) {
		if (all(lessThan(abs(centre.xz - roofs[i].xy), roofs[i].zw)) && centre.y < (i>=4 ? 4.65 : 3.9)) strength=0.0;
	}
	vec2 rel = centre.xz - pickup.xz;
	vec2 cab = vec2(dot(rel,vec2(cos(heading),-sin(heading))), dot(rel,vec2(sin(heading),cos(heading))));
	if(abs(cab.x)<0.91 && cab.y>-0.76 && cab.y<0.72 && centre.y<pickup.y+2.02) strength=0.0;
	float diameter = mix(0.018,0.065,seed.y*seed.y);
	shape = seed.x * 6.28 + flutter;
	VERTEX = centre - MODEL_MATRIX[3].xyz + diameter * (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y);
}
void fragment() {
	vec2 p = UV - 0.5;
	float edge = 0.33 + 0.055*cos(6.0*(atan(p.y,p.x+0.00001)+shape));
	ALBEDO = mix(vec3(0.38,0.45,0.54),vec3(0.95,0.97,1.0),daylight);
	ALPHA = strength * (1.0 - smoothstep(edge-0.10,edge+0.11,length(p)));
}
