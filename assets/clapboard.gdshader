shader_type spatial;

uniform vec4 paint : source_color;
uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local;
varying vec3 face;

void vertex() {
	local = VERTEX;
	face = NORMAL;
}

void fragment() {
	float across = abs(face.x) > 0.5 ? local.z : local.x;
	vec2 uv = vec2(local.y * 0.79, across * 0.43);
	float grain = dot(texture(timber, uv).rgb, vec3(0.3, 0.58, 0.12));
	float board = (local.y + 2.0) / 0.20;
	float width = max(fwidth(board), 0.012);
	float groove = (1.0 - smoothstep(0.0, 0.085 + width, fract(board))) * (1.0 - smoothstep(0.16, 0.75, width));
	float damp = 1.0 - smoothstep(-1.94, -1.60, local.y + 0.11 * grain);
	ALBEDO = paint.rgb * (0.73 + 0.56 * grain) * (1.0 - 0.36 * groove - 0.18 * damp);
	ROUGHNESS = 0.82;
}
