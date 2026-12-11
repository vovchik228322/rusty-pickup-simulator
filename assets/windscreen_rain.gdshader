shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float water;
uniform float lanes[48];
uniform float motion;
varying vec2 pane;

void vertex() { pane=UV; }

float swept_water(vec2 p,float pivot,float current) {
	vec2 v=p-vec2(pivot,0.023);
	float angle=atan(v.y,-v.x);
	float radius=length(v);
	if (angle<0.043 || angle>1.675 || radius<0.118 || radius>0.603) return current;
	float band=clamp((angle-0.045)/1.63*47.0,0.0,47.0);
	int a=int(floor(band));
	return min(current,mix(lanes[a],lanes[min(47,a+1)],fract(band)));
}

vec2 beads(vec2 uv,vec2 scale,float amount) {
	vec2 grid=uv*scale;
	vec2 id=floor(grid);
	vec2 rnd=fract(sin(vec2(dot(id,vec2(71.3,19.7)),dot(id,vec2(9.7,51.13))))*4375.52);
	vec2 pos=fract(grid)-0.25-0.50*rnd;
	float radius=(0.105+0.17*rnd.x)*sqrt(amount);
	float d=length(pos);
	float aa=max(0.018,length(fwidth(grid))*0.5);
	float cover=1.0-smoothstep(radius-aa,radius+aa,d);
	float glint=1.0-smoothstep(0.0,max(radius*0.65,0.015),length(pos-vec2(-0.34,0.42)*radius));
	return vec2(cover,glint)*smoothstep(rnd.y*0.53,rnd.y*0.53+0.20,amount);
}

void fragment() {
	float amount=swept_water(pane,0.67,swept_water(pane,-0.13,water));
	vec2 drops=beads(pane,vec2(36,38),amount);
	drops+=0.68*beads(pane+vec2(0.32,TIME*(0.012+motion*0.014)),vec2(22,16),amount);
	ALBEDO=mix(vec3(0.095,0.14,0.16),vec3(0.87,0.93,0.94),clamp(drops.y/max(drops.x,0.01)*2.8,0.0,1.0));
	ALPHA=clamp(0.48*drops.x+0.24*drops.y,0.0,0.76);
}
