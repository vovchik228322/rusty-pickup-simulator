shader_type spatial;
uniform sampler2D turf : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D response : repeat_enable, filter_linear_mipmap;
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
	vec3 grass = texture(turf,uv).rgb;
	vec3 dry = texture(soil,p*0.47).rgb;
	float erosion = smoothstep(0.12,0.46,slope+0.115*(detail-0.42));
	float tint = smoothstep(0.20,0.77,patch+0.19*detail);
	vec3 blades = grass*mix(vec3(0.73,0.78,0.72),vec3(0.92,0.85,0.68),tint);
	ALBEDO = mix(blades,dry*vec3(0.84,0.87,0.77),erosion*0.85);
	// Terrain meshes have world-space UVs, so reconstruct the basis from their slope.
	vec3 up = normalize((INV_VIEW_MATRIX*vec4(NORMAL,0.0)).xyz);
	vec3 tangent = normalize(vec3(1.0,0.0,0.0)-up*up.x);
	vec3 bend = mix(texture(turf_normal,uv).rgb,texture(soil_normal,p*0.47).rgb,erosion)*2.0-1.0;
	vec3 surface = normalize(up+0.43*(tangent*bend.x+cross(tangent,up)*bend.y));
	NORMAL = normalize((VIEW_MATRIX*vec4(surface,0.0)).xyz);
	ROUGHNESS = mix(texture(response,uv).g,0.94,erosion);
	SPECULAR = 0.22;
}
