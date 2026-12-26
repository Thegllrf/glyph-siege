shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Embers in the air and paper lanterns far away. All the motion is made here.
// UV: corner. UV2.x: seed. COLOR.a: 0 ember, 1 lantern.
#include "res://scene/renderer.gdshaderinc"

uniform float embers;
uniform float lanterns;
uniform float clock;
uniform float drift;
varying float glow;

void vertex() {
	float seed = UV2.x;
	float kind = COLOR.a;
	vec3 home = VERTEX;
	float rise = fract(seed*7.31+clock*mix(.045+.05*seed,.0035,kind));
	vec3 at = home+vec3(rise*mix(9.,14.,kind)+sin(clock*.7+seed*40.)*mix(.5,.9,kind),rise*mix(9.,24.,kind),sin(clock*.5+seed*70.)*.6);
	float share = mix(embers,lanterns,kind);
	glow = sin(PI*rise)*step(fract(seed*13.7),share)*mix(.6+.4*sin(clock*6.+seed*50.),.85+.15*sin(clock*2.+seed*30.),kind);
	float size = mix(.030+.035*fract(seed*5.),.40,kind)*step(.01,glow);
	vec2 corner = (UV-.5)*2.*size*vec2(1.,mix(1.,1.35,kind));
	VERTEX = at+(INV_VIEW_MATRIX*vec4(corner,0.,0.)).xyz;
}

void fragment() {
	vec2 q = (UV-.5)*2.;
	float body = 1.-smoothstep(.25,1.,length(q));
	ALBEDO = mix(vec3(2.2,.62,.16),mix(vec3(1.4,.50,.13),vec3(1.7,1.,.45),step(q.y,.2)),COLOR.a)*body*glow;
	ALBEDO = shown(ALBEDO);
}
