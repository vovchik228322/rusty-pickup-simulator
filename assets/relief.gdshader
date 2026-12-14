shader_type canvas_item;
render_mode unshaded;
uniform sampler2D elevations : filter_linear, repeat_disable;
uniform vec2 center;
uniform vec2 extent;

float height_at(vec2 pos){
	return texture(elevations, pos/3000.0 + vec2(0.5)).r * 51.0 - 16.0;
}

void fragment(){
	vec2 p = center + (UV-vec2(0.5)) * extent;
	float h = height_at(p);
	float slope = height_at(p+vec2(2.0,3.0))-height_at(p-vec2(2.0,3.0));
	vec3 low = vec3(0.18,0.27,0.265);
	vec3 high = vec3(0.43,0.53,0.44);
	vec3 color = mix(low,high,smoothstep(-3.0,22.0,h));
	color *= 1.0+clamp(slope*0.079,-0.2,0.2);
	float line = abs(fract((h+1.5)/4.0)-0.5);
	float width = clamp(fwidth(h)*0.13,0.018,0.13);
	color *= 1.0-0.18*(1.0-smoothstep(0.0,width,line));
	vec2 grid = abs(fract(p/100.0-vec2(0.5))-vec2(0.5));
	color += vec3(0.047)*(1.0-smoothstep(0.0,0.009*extent.x/720.0,min(grid.x,grid.y)));
	if (max(abs(p.x),abs(p.y))>1480.0) color = vec3(0.09,0.14,0.14);
	COLOR=vec4(color,1.0);
}
