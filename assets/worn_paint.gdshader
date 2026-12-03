shader_type spatial;

uniform vec4 paint : source_color = vec4(0.55, 0.26, 0.16, 1.0);
uniform vec4 corrosion : source_color = vec4(0.32, 0.15, 0.08, 1.0);
uniform float rust_remaining = 1.0;
uniform float wear = 1.0;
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
	float stain = texture(patina, sample_position * 0.83 + vec2(0.27,0.18)).r;
	vec2 uv_edge = min(fract(UV),1.0-fract(UV));
	float seam = exp(-min(uv_edge.x,uv_edge.y)*32.0);
	float damage = grain.r * 0.42 + stain * 0.60 + seam * 0.125 + (grain.g - 0.5) * 0.05;
	damage += (1.0-wear)*-0.18;
	float rust = smoothstep(0.59, 0.72, damage + seam * 0.06 - (1.0-rust_remaining)*0.20) * rust_remaining;
	float primer = smoothstep(0.53,0.63,damage) * (1.0-rust) * rust_remaining;
	float bare = smoothstep(0.81, 0.93, grain.b) * (1.0 - rust);
	ALBEDO = mix(paint.rgb * (0.73 + grain.g * 0.47), corrosion.rgb * (0.5 + grain.g * 0.80), rust);
	ALBEDO = mix(ALBEDO, vec3(0.29,0.24,0.18), primer*0.52);
	ALBEDO = mix(ALBEDO, vec3(0.35, 0.32, 0.27), bare * 0.45);
	float streak = texture(patina, sample_position * vec2(5.5, 0.35)).r;
	float grit = texture(patina, sample_position * 13.0).g;
	float scuff = smoothstep(0.84,0.98,texture(patina,sample_position*vec2(0.8,5.0)).b);
	ALBEDO = mix(ALBEDO,vec3(0.31,0.29,0.23),scuff*0.52);
	ALBEDO *= 1.0 - 0.14 * smoothstep(0.49,0.75,streak) * (1.0-axis.y);
	float polish = smoothstep(0.24,0.78,grain.g);
	SPECULAR = mix(0.72,0.23,rust);
	ROUGHNESS = mix(0.32 + 0.24 * polish, 0.95, rust);
	METALLIC = mix(0.28 + bare*0.38,0.02,rust);
	CLEARCOAT = (1.0-rust)*(1.0-primer)*0.63;
	CLEARCOAT_ROUGHNESS = 0.21 + 0.11*stain;
	vec3 dp = dFdx(VERTEX), dq = dFdy(VERTEX);
	vec3 u = cross(dq,NORMAL), v = cross(NORMAL,dp);
	float h = grit*(0.00006+rust*0.00042);
	float det = dot(dp,u);
	NORMAL = normalize(NORMAL-sign(det)*(dFdx(h)*u+dFdy(h)*v)/max(abs(det),0.000001));
}
