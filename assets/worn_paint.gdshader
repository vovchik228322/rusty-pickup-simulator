shader_type spatial;

uniform vec4 paint : source_color = vec4(0.55, 0.26, 0.16, 1.0);
uniform vec4 corrosion : source_color = vec4(0.32, 0.15, 0.08, 1.0);
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
varying vec3 surface_position;
varying vec3 surface_normal;

void vertex() {
	surface_position = VERTEX;
	surface_normal = NORMAL;
}

void fragment() {
	vec3 axis = abs(normalize(surface_normal));
	vec2 sample_position = axis.x > 0.5 ? surface_position.zy :
		(axis.y > 0.5 ? surface_position.xz : surface_position.xy);
	vec3 grain = texture(patina, sample_position * 3.1 + vec2(0.39, 0.68)).rgb;
	float rust = smoothstep(0.55, 0.73, grain.r + (grain.g - 0.5) * 0.12);
	float bare = smoothstep(0.81, 0.93, grain.b) * (1.0 - rust);
	ALBEDO = mix(paint.rgb * (0.73 + grain.g * 0.47), corrosion.rgb * (0.5 + grain.g * 0.80), rust);
	ALBEDO = mix(ALBEDO, vec3(0.35, 0.32, 0.27), bare * 0.45);
	ROUGHNESS = mix(0.54 + 0.16 * grain.g, 0.95, rust);
	METALLIC = mix(0.26, 0.02, rust);
}
