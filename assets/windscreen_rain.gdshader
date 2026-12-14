shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D background : hint_screen_texture, filter_linear, repeat_disable;
uniform float water;
uniform float lanes[48];
uniform float motion;
uniform float flow;
uniform float blade_angle;
uniform float sweep;
varying vec2 pane;

void vertex() { pane=UV; }

// The same angular samples as the two physical blades, in metres along the glass.
vec2 swept_water(vec2 p,float pivot,vec2 state) {
	vec2 v=p-vec2(pivot,0.0255);
	float angle=atan(v.y,-v.x);
	float radius=length(v);
	if (angle<0.043 || angle>1.675 || radius<0.117 || radius>0.608) return state;
	float band=clamp((angle-0.045)/1.63*47.0,0.0,47.0);
	int a=int(floor(band));
	float wet=mix(lanes[a],lanes[min(47,a+1)],fract(band));
	float edge=smoothstep(0.117,0.125,radius)*(1.0-smoothstep(0.595,0.608,radius));
	float front=(angle-blade_angle)*radius*sweep;
	float ridge=(1.0-smoothstep(0.001,0.004,abs(front-0.014)))*abs(sweep);
	float streak=pow(0.5+0.5*sin(radius*842.0+sin(radius*153.0)*2.1),8.0);
	float wipe=edge*(1.0-smoothstep(0.025,0.18,wet));
	return vec2(min(state.x,mix(water,wet,edge)),max(state.y,water*(ridge*edge+0.14*streak*wipe)));
}

vec3 noise3(vec2 cell) {
	vec3 p=fract(vec3(cell.xyx)*vec3(0.1031,0.1030,0.0973));
	p+=dot(p,p.yxz+33.33);
	return fract((p.xxy+p.yzz)*p.zyx);
}

// xy is the lens normal, z is its silhouette, w is the glint.
vec4 lens(vec2 p,float r,float aa) {
	vec2 q=p/max(0.001,r);
	float d=length(q);
	float cover=1.0-smoothstep(1.0-aa,1.0+aa,d);
	float glint=1.0-smoothstep(0.07,0.34+aa,length(q-vec2(-0.31,0.46)));
	return vec4(q*cover,cover,glint*cover);
}

vec4 beads(vec2 p,float scale,float wet,float px) {
	vec2 grid=p*scale;
	vec3 seed=noise3(floor(grid));
	float size=(0.045+0.159*pow(seed.z,2.0))*(0.6+0.4*wet);
	vec2 local=fract(grid)-0.25-0.50*seed.xy;
	local.y*=0.93-0.14*seed.x;
	float appear=smoothstep(0.03+seed.y*0.79,0.22+seed.y*0.79,wet);
	return lens(local,size,min(0.95,px*scale/size))*appear;
}

vec4 rivulets(vec2 p,float wet,float px) {
	// Each vertical channel hesitates and releases independently. The tail
	// narrows uphill and leaves beads along the path followed by its head.
	float column=floor(p.x*13.0);
	vec3 seed=noise3(vec2(column,71.0));
	float t=flow*(0.51+seed.x*1.3)+seed.z*18.0;
	float y=fract(p.y*1.43+t+0.115*sin(t*5.8))-0.22;
	float s=p.y*74.0+seed.x*139.0;
	float x=(fract(p.x*13.0)-0.25-0.5*seed.y)/13.0+0.0018*sin(s)+0.0039*sin(s*0.37);
	float r=0.0045+0.0038*seed.x;
	vec4 head=lens(vec2(x,y*(0.43-0.14*motion)),r,min(0.75,px/r));
	float tail=smoothstep(0.0,0.012,y)*(1.0-smoothstep(0.02,0.35,y));
	float w=(0.0013+0.0007*sin(s*2.7))*tail;
	float filament=(1.0-smoothstep(w,w+px,abs(x)))*tail;
	vec4 trail=vec4(sign(x)*0.46,0.0,0.47,0.055)*filament;
	return (head+trail)*smoothstep(0.24+seed.z*0.38,0.87,wet);
}

void fragment() {
	vec2 wet=swept_water(pane,0.67,swept_water(pane,-0.13,vec2(water,0.0)));
	float px=clamp(length(fwidth(pane))*0.39,0.00018,0.004);
	vec4 d=beads(pane,29.0,wet.x,px);
	d+=0.68*beads(pane+vec2(0.731,0.341),71.0,wet.x,px);
	d+=rivulets(pane,wet.x,px);
	float cover=clamp(d.z+wet.y,0.0,1.0);
	if (cover<0.01) discard;
	vec2 offset=vec2(d.x,-d.y)*vec2(0.007,0.012)+vec2(0.0,0.003*wet.y);
	vec3 scene=textureLod(background,clamp(SCREEN_UV+offset,vec2(0.001),vec2(0.999)),0.0).rgb;
	float rim=smoothstep(0.48,0.94,length(d.xy));
	vec3 reflection=vec3(0.72,0.87,1.0)*max(0.0,-d.y)*0.39;
	ALBEDO=scene*(0.79-0.39*rim)+reflection+vec3(0.96,0.99,1.0)*(d.w+0.32*wet.y);
	ALPHA=0.89*cover;
}
