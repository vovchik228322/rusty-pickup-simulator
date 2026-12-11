shader_type spatial;
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D turf_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D variation : repeat_enable, filter_linear_mipmap;
varying vec3 at;
varying float slope;
void vertex() {
	at = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	slope = 1.0-NORMAL.y;
}
void fragment() {
	vec2 p = at.xz;
	float patch = texture(variation,p*0.0042+vec2(0.37,0.84)).r;
	float detail = texture(variation,p*0.025).r;
	vec2 uv = p*0.31;
	float erosion = smoothstep(0.23,0.53,slope+0.095*(detail-0.45));
	float grain = texture(turf,uv).g;
	float drift = sin(dot(p,vec2(0.62,0.19))+detail*6.0+patch*3.0);
	float light = clamp(0.39*patch+0.39*detail+0.12*drift+0.14*grain,0.0,1.0);
	vec3 snow = mix(vec3(0.54,0.66,0.74),vec3(0.93,0.95,0.94),light);
	ALBEDO = mix(snow,texture(soil,p*0.47).rgb*vec3(0.62,0.67,0.70),erosion*0.60);
	// Terrain meshes have world-space UVs, so reconstruct the basis from their slope.
	vec3 up = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 tangent = normalize(vec3(1.0,0.0,0.0)-up*up.x);
	vec3 bend = mix(texture(turf_normal,uv).rgb,texture(soil_normal,p*0.47).rgb,erosion)*2.0-1.0;
	vec3 surface = normalize(up+0.12*(tangent*bend.x+cross(tangent,up)*bend.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(surface,0.0)).xyz);
	ROUGHNESS = 0.88+0.07*grain;
	SPECULAR = 0.22;
}
