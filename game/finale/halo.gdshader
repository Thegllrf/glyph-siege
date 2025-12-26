shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The 太极 with its eight signs, drawn in light, stands up behind the winner.
#include "res://scene/renderer.gdshaderinc"

uniform float open; // 0 to 1: the drawing runs once around.
uniform float clock;
uniform vec3 tint : source_color;
const int SIGNS[8] = {7, 6, 5, 4, 0, 1, 2, 3}; // In a circle, a bit for every whole line.

float stripe(float d, float r) {
	float aa = max(.0015,fwidth(d)*.9);
	return 1.-smoothstep(r-aa,r+aa,abs(d));
}

vec2 turned(vec2 p, float a) {
	return mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*p;
}

void fragment() {
	vec2 p = (UV*2.-1.)*vec2(1.,-1.);
	float r = length(p);
	float angle = atan(p.x,p.y);
	float drawn = smoothstep(0.,.06,open*1.08-(angle/TAU+.5));

	// Each half of the seam is one half of a circle with half the radius.
	const float CORE = .50;
	vec2 s = turned(p,clock*.12)/CORE;
	float right = step(0.,s.x);
	float bend = mix(length(s-vec2(0.,.5)),length(s-vec2(0.,-.5)),right)-.5;
	float aa = max(.003,fwidth(r)/CORE);
	float yang = smoothstep(-aa,aa,mix(bend,-bend,right));
	float dark_eye = length(s-vec2(0.,-.5)), pale_eye = length(s-vec2(0.,.5));
	yang = mix(yang,0.,1.-smoothstep(.15-aa,.15+aa,dark_eye));
	yang = mix(yang,1.,1.-smoothstep(.15-aa,.15+aa,pale_eye));
	float inside = 1.-smoothstep(CORE-.003,CORE+.003,r);
	float lines = (1.-smoothstep(.012-aa,.012+aa,abs(bend)))*inside+stripe(r-CORE,.006)+stripe(r-.545,.0025);

	// The eight signs turn the other way.
	vec2 q = turned(p,-clock*.05);
	float sector = atan(q.x,q.y)*8./TAU+8.;
	int which = int(mod(floor(sector+.5),8.));
	float off = (fract(sector+.5)-.5)*TAU/8.*r;
	float signs = 0.;
	for (int i = 0; i < 3; i++) {
		float whole = float((SIGNS[which]>>i)&1);
		float bar = stripe(r-(.635+.055*float(i)),.013)*(1.-smoothstep(.105,.110,abs(off)));
		signs += bar*max(whole,smoothstep(.016,.022,abs(off)));
	}
	lines += signs*.9+stripe(r-.83,.004)+stripe(r-.87,.0022);
	lines += stripe(r-.85,.012)*stripe(fract(angle*36./TAU)-.5,.05)*.8;

	float veil = exp(-abs(r-CORE)*9.)*.30+exp(-abs(r-.84)*16.)*.16;
	float glow = yang*inside*.80+lines+veil;
	glow *= drawn*(1.-smoothstep(.90,1.,r));
	vec3 light = mix(light_of(tint),vec3(1.,.90,.66),clamp(yang*inside+lines*.4,0.,1.));
	// The dark half keeps the bright sky away from the figure in front.
	float shade = max(inside*.90,.50*(1.-smoothstep(.84,.92,r)))*drawn;
	ALPHA = clamp(max(glow,shade),0.,1.);
	ALBEDO = mix(vec3(.010,.052,.060),light*1.25,clamp(glow/max(max(glow,shade),.001),0.,1.));
	ALPHA = cover(ALBEDO,ALPHA);
	ALBEDO = shown(ALBEDO);
}
