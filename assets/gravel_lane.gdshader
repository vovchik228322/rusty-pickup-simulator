shader_type spatial;

uniform sampler2D gravel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D variation : repeat_enable, filter_linear_mipmap;
uniform float center_z;
varying vec2 ground;

void vertex() {
	ground = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float coarse = texture(variation, ground * 0.045).r;
	float fine = texture(variation, ground * 0.22).r;
	vec2 uv = ground * 0.44 + vec2(0.13, 0.07) * coarse;
	vec3 stones = texture(gravel, uv).rgb;
	float offset = ground.y - center_z + 0.16 * sin(ground.x * 0.12) + (coarse - 0.5) * 0.44;
	float wheels = 1.0 - smoothstep(0.17, 0.51, abs(abs(offset) - 0.90) + (fine - 0.5) * 0.19);
	float verge = smoothstep(2.40, 3.65, abs(offset) + 0.50 * coarse);
	vec3 snow = mix(vec3(0.50,0.58,0.64),vec3(0.87,0.90,0.90),coarse);
	vec3 track = mix(stones*0.71,vec3(0.47,0.53,0.55),0.40+fine*0.32);
	ALBEDO = mix(snow,track,wheels*(1.0-verge));
	ROUGHNESS = mix(0.95, 0.80, wheels);
	SPECULAR = 0.20;
}
