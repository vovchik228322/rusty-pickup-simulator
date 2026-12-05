shader_type sky;

uniform sampler2D cloud_map : repeat_enable, filter_linear_mipmap;
uniform float daylight = 1.0;

uniform float overcast = 0.0;
uniform float cloud_drift = 0.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = max(0.0,d.y);
	float air = pow(h,0.52);
	vec3 day = mix(vec3(0.63,0.74,0.82),vec3(0.105,0.285,0.55),air);
	vec3 night = mix(vec3(0.065,0.081,0.109),vec3(0.011,0.019,0.044),air);
	vec3 sky_value = mix(night,day,daylight);
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(0.45,0.70,0.3));
	float sun = max(dot(d,sun_dir),0.0);
	float low_sun = 1.0-smoothstep(0.22,0.55,sun_dir.y);
	vec3 warm = mix(vec3(1.0,0.93,0.79),vec3(1.0,0.60,0.34),low_sun);
	sky_value += daylight * warm * (0.18*pow(sun,12.0)+0.30*pow(sun,80.0));
	// Project convolved cloud cover onto two curved layers. The finite horizon keeps sampling stable.
	vec2 uv = d.xz / (0.22+h) * 0.27;
	vec3 clouds = texture(cloud_map,uv+vec2(0.42+cloud_drift,0.17)).rgb;
	float veil = texture(cloud_map,uv*0.52+vec2(0.77,0.61)).b;
	sky_value = mix(sky_value,mix(night,vec3(0.83,0.86,0.86),daylight),smoothstep(0.47,0.83,veil)*0.28);
	float cover = smoothstep(0.27,0.78,clouds.r+overcast*0.56) * smoothstep(-0.02,0.16,h);
	vec3 cloud = mix(vec3(0.36,0.44,0.52),vec3(0.95,0.95,0.90),smoothstep(0.24,0.73,clouds.g));
	cloud *= mix(vec3(1.0),warm,0.38*low_sun);
	cloud=mix(cloud,vec3(0.27,0.33,0.39)*(0.72+0.52*clouds.g),overcast*0.85);
	sky_value=mix(sky_value,mix(night,vec3(0.43,0.49,0.55),daylight),overcast*0.7);
	float twilight = 1.0-smoothstep(0.08,0.36,abs(daylight-0.44));
	sky_value += vec3(0.27,0.09,0.022)*twilight*pow(1.0-clamp(h,0.0,1.0),5.0)*(0.22+0.78*sun);
	// A fixed direction on the sky sphere keeps the moon in the same place in reflections.
	vec3 moon_dir = normalize(vec3(-0.49,0.36,0.78));
	float moon_angle = length(d-moon_dir);
	float disc = 1.0-smoothstep(0.016,0.0178,moon_angle);
	float phase = smoothstep(0.012,0.017,length(d-normalize(moon_dir+vec3(0.011,0.002,0.006))));
	float moonlight = 1.0-smoothstep(0.13,0.45,daylight);
	sky_value += vec3(0.75,0.83,0.93)*moonlight*(disc*(0.14+0.86*phase)+0.075*exp(-18.0*moon_angle));
	sky_value = mix(sky_value,mix(night*1.38,cloud,daylight),cover*0.94);
	sky_value += warm*(1.0-cover)*daylight*2.8*smoothstep(0.99992,0.99998,sun);
	COLOR = mix(mix(vec3(0.022,0.027,0.026),vec3(0.11,0.14,0.105),daylight),sky_value,smoothstep(-0.13,0.025,d.y));
}
