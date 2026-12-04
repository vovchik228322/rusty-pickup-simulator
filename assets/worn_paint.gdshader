shader_type spatial;

uniform vec4 paint : source_color = vec4(0.55,0.26,0.16,1.0);
uniform vec4 corrosion : source_color = vec4(0.42,0.23,0.12,1.0);
uniform float rust_remaining = 1.0;
uniform float wear = 1.0;
uniform vec3 panel_offset;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 surface_position;
varying vec3 surface_normal;

void vertex() {
	surface_position = VERTEX + panel_offset;
	surface_normal = NORMAL;
}

void fragment() {
	vec3 axis = abs(normalize(surface_normal));
	vec3 p = surface_position;
	vec2 uv = axis.x > 0.5 ? p.zy : (axis.y > 0.5 ? p.xz : p.xy);
	vec3 grain = texture(patina,uv*1.65).rgb;
	float island = texture(patina,uv*0.49+vec2(0.21,0.67)).r;
	// Water collects on the rockers and spray reaches the lips of the wheel arches.
	float sill = 1.0-smoothstep(0.55,1.18,p.y);
	vec2 wheel = vec2(abs(p.z+0.02)-1.52,p.y-0.45);
	float arch = 1.0-smoothstep(0.035,0.16,abs(length(wheel)-0.50));
	float exposure = axis.x*(0.13*sill+0.12*arch);
	float damage = 0.65*island+0.35*grain.r+exposure-0.12*(1.0-wear);
	float threshold = mix(1.10,0.622,rust_remaining);
	float rust = smoothstep(threshold,threshold+0.041,damage)*rust_remaining;
	float flake = smoothstep(threshold-0.022,threshold,damage)*rust_remaining;
	float scratch = grain.b*(1.0-rust);
	vec3 enamel = paint.rgb*(0.92+0.12*island);
	vec3 patina_color = corrosion.rgb*mix(vec3(0.32,0.29,0.24),vec3(1.24,0.92,0.67),grain.g);
	ALBEDO = mix(mix(enamel,vec3(0.19,0.16,0.13),flake*0.68),patina_color,rust);
	ALBEDO = mix(ALBEDO,vec3(0.30,0.28,0.24),scratch*0.46);
	ROUGHNESS = mix(0.35+0.12*island,0.82+0.14*grain.g,rust);
	METALLIC = mix(0.07+scratch*0.5,0.02,rust);
	SPECULAR = mix(0.56,0.25,rust);
	vec3 dp = dFdx(VERTEX), dq = dFdy(VERTEX);
	vec3 u = cross(dq,NORMAL), v = cross(NORMAL,dp);
	float h = (grain.g-0.5)*(0.000035+rust*0.0012);
	float det = dot(dp,u);
	NORMAL = normalize(NORMAL-sign(det)*(dFdx(h)*u+dFdy(h)*v)/max(abs(det),0.000001));
}
