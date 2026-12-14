shader_type spatial;
uniform sampler2D patina : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color;
uniform bool soft_trim;
uniform float metal;
uniform float rough;
varying vec3 local;
varying vec3 axis;

void vertex() {
	local = VERTEX;
	axis = NORMAL;
}

void fragment() {
	vec3 n = abs(normalize(axis));
	vec2 uv = n.x > max(n.y,n.z) ? local.yz : (n.y > n.z ? local.xz : local.xy);
	vec3 grain = texture(patina,uv*4.8).rgb;
	float cloud = texture(patina,uv*1.73).g;
	float rim = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
	vec3 base = tint.rgb*(0.78+0.22*grain.g+0.17*cloud);
	if (soft_trim) {
		// Woven canvas and scuffed saddle leather catch light on their edges.
		ALBEDO = base*(0.88+0.24*grain.r)+tint.rgb*rim*0.23;
		ROUGHNESS = clamp(rough+0.2*(grain.g-0.5),0.0,1.0);
	} else {
		ALBEDO = mix(base,vec3(0.25,0.27,0.23),grain.b*0.54);
		ROUGHNESS = clamp(rough+grain.b*0.26+0.17*(cloud-0.5),0.1,0.94);
	}
	METALLIC = metal;
	vec3 dp = dFdx(VERTEX), dq = dFdy(VERTEX);
	vec3 u = cross(dq,NORMAL), v = cross(NORMAL,dp);
	float h = (grain.g-0.5)*(soft_trim ? 0.00052 : 0.00009);
	float det = dot(dp,u);
	NORMAL = normalize(NORMAL-sign(det)*(dFdx(h)*u+dFdy(h)*v)/max(abs(det),0.000001));
}
