shader_type spatial;
render_mode cull_disabled;
uniform sampler2D textile : source_color, filter_linear_mipmap_anisotropic;
void vertex() {
	float fold = sin(UV.x * 47.0 + UV.y * 1.8);
	VERTEX.z += (0.045 * fold + 0.013 * sin(UV.x * 119.0)) * (0.35 + UV.y);
	VERTEX.y -= 0.055 * sin(UV.x * 3.14159);
	NORMAL = normalize(vec3(-0.31 * cos(UV.x * 47.0 + UV.y * 1.8), 0.0, 1.0));
}
void fragment() {
	ALBEDO = texture(textile, UV).rgb;
	ROUGHNESS = 0.92;
}
