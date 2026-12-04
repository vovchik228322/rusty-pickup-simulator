shader_type spatial;
render_mode cull_disabled, depth_draw_never, specular_schlick_ggx;

// Fresnel reflectance of an air/glass interface with n ≈ 1.52.
uniform bool closed_sheet = false;
uniform bool cut_edges = false;
uniform float face_reflectance = 0.043;
varying vec3 local_normal;

void vertex() {
	local_normal = NORMAL;
}

void fragment() {
	if (closed_sheet && !FRONT_FACING) {
		discard;
	}
	float incidence = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float reflection = face_reflectance + (1.0-face_reflectance)*pow(1.0-incidence,5.0);
	float edge = cut_edges ? 1.0-smoothstep(0.55,0.96,abs(normalize(local_normal).x)) : 0.0;
	float absorption = mix(0.013,0.76,edge);
	float opacity = reflection+(1.0-reflection)*absorption;
	// Alpha scales the whole shaded pixel. Weight the reflected and absorbed components separately.
	float mirror_weight = reflection/max(opacity,0.001);
	ALBEDO = mix(vec3(0.075,0.29,0.20),vec3(0.94,0.98,1.0),mirror_weight);
	METALLIC = mirror_weight;
	ROUGHNESS = mix(0.067,0.16,edge);
	SPECULAR = 0.5;
	ALPHA = opacity;
}
