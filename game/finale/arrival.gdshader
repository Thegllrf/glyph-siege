shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The ground below a great enemy that arrives. 死 breaks out of a burst of ink with embers in its
// cracks, 將 comes down on a golden seal. Lies below every warning and is gone after two seconds.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float age;
uniform bool general;
const float LANDING = 1.; // ENTRY in boss/general.gd.
const float GONE = 2.2;

float stripe(float d, float r) {
	float aa = max(.002,fwidth(d)*.8);
	return 1.-smoothstep(r-aa,r+aa,abs(d));
}

void fragment() {
	vec2 p = UV*2.-1.;
	float r = length(p);
	vec2 way = p/max(r,.001);
	float angle = atan(p.y,p.x+.0001);
	float left = 1.-smoothstep(1.3,GONE,age);
	if (general) {
		float t = clamp(age/LANDING,0.,1.);
		float after = max(0.,age-LANDING);
		float ring = mix(.96,.56,t*t);
		float lines = stripe(r-ring,.012)+stripe(r-ring*.88,.005)+stripe(r-.34,.008)*t;
		float sector = abs(fract(angle*8./TAU)-.5);
		lines += stripe(sector,.05*(1.-r))*step(.34,r)*step(r,ring*.88)*t*.8;
		float blaze = exp(-after*5.)*step(LANDING,age);
		float glow = lines*(.45+.55*t)+blaze*exp(-r*4.2)*1.2+.16*t*exp(-r*2.4);
		glow *= left*(1.-smoothstep(.9,1.,r));
		ALBEDO = mix(vec3(1.5,.72,.18),vec3(2.2,1.7,.9),blaze);
		ALPHA = clamp(glow,0.,1.);
	} else {
		float reach = .92*(1.-exp(-age*7.));
		float tongue = texture(grain,way*.21+.37).r*.7+texture(grain,way*.55+.11).g*.3;
		float front = reach*clamp(.30+1.15*tongue,.2,1.);
		float body = 1.-smoothstep(front*.82,front,r+(texture(grain,p*1.3).b-.5)*.10);
		float vein = 1.-abs(texture(grain,p*.42+.2).r*2.-1.);
		float crack = smoothstep(.93,.99,vein)*exp(-age*1.7)*(1.-r);
		float rim = smoothstep(front*.70,front*.94,r)*exp(-age*3.4);
		ALBEDO = vec3(.004,.004,.006)+vec3(2.6,.42,.10)*(crack*1.5+rim*.55);
		ALPHA = clamp(body*(.80+crack)*left,0.,1.);
	}
	ALPHA = cover(ALBEDO,ALPHA);
	ALBEDO = shown(ALBEDO);
}
