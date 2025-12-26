shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never;
#include "res://scene/renderer.gdshaderinc"
uniform vec3 tint : source_color;
uniform float elapsed;
uniform float boost;
void fragment(){
	vec2 p=(UV-.5)*2.;
	float angle=atan(p.y,p.x);
	float r=length(p);
	float aa=max(fwidth(r),.002);
	float a=angle+elapsed*.29;
	float cuts=smoothstep(.16,.2,abs(sin(a*3.0)));
	float edge=(1.-smoothstep(.013,.013+aa,abs(r-.72)))*cuts;
	float core=exp(-abs(r-.65)*36.)*1.32;
	float outer=(1.-smoothstep(.004,.004+aa,abs(r-.85)))*boost;
	float tick=step(.88,cos(48.*a))*step(.76,r)*step(r,.813)*boost;
	float wheel=pow(max(0.,cos(2.*a-1.1*elapsed+r*8.)),8.)*exp(-abs(r-.55)*6.);
	float glow=.38*(1.-smoothstep(.18,.92,r));
	ALBEDO=light_of(tint)*(edge*2.0+core+outer+tick+wheel+glow);
	ALPHA=.76;
	ALBEDO = added(ALBEDO, ALPHA);
}
