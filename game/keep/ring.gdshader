shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never;
// Flat ring with the eight trigrams. The lit trigrams count the remaining health.
#include "res://scene/renderer.gdshaderinc"

const vec3 EMBER = vec3(1.0, .17, .035);
const vec3 HIT = vec3(1.0, .19, .11);
// Three lines from the centre outwards, in the order of the Fuxi arrangement.
const int GUA[8] = {7, 6, 2, 4, 0, 1, 5, 3};
uniform vec3 tint : source_color;
uniform float elapsed;
uniform float strike;
uniform float wound;
uniform float life = 1.0;
uniform float rise = 1.0;

float stripe(float d, float r, float aa) {
	return 1.0-smoothstep(r-aa, r+aa, abs(d));
}

void fragment() {
	vec2 p = (UV-.5)*5.6;
	float r = length(p);
	float aa = max(.003,fwidth(r)*.8);
	float turn = fract((atan(p.x,-p.y)-elapsed*.11)/TAU+.0625)*8.;
	int slot = int(min(floor(turn),7.));
	float bend = (fract(turn)-.5)*TAU/8.;
	vec2 q = vec2(sin(bend),cos(bend))*r-vec2(0.,2.2);

	float bars = 0.;
	for (int i = 0; i < 3; i++) {
		float broken = 1.-float((GUA[slot]>>i)&1);
		float line = stripe(q.y-float(i-1)*.165,.047,aa)*stripe(q.x,.36,aa);
		bars += line*(1.-broken*stripe(q.x,.065,aa));
	}
	float share = clamp(life*8.-float(slot),0.,1.);
	float rails = stripe(r-1.80,.011,aa)+stripe(r-2.60,.022,aa)+stripe(r-2.68,.008,aa);
	float ticks = stripe(r-2.64,.03,aa)*smoothstep(.93,.98,cos((turn/8.)*TAU*64.));
	float studs = stripe(length(vec2(sin(bend-PI/8.*sign(bend)),cos(bend-PI/8.*sign(bend)))*r-vec2(0.,2.2))-.05,.016,aa);
	float band = (1.-smoothstep(2.70-aa,2.70+aa,r));
	float alive = step(.0001,life);

	vec3 glow = mix(light_of(tint),EMBER,min(1.,wound*2.));
	float wave = exp(-abs(r-mix(1.6,2.9,rise))*9.)*(1.-smoothstep(.0,1.,rise));
	ALBEDO = mix(vec3(.012,.016,.019),vec3(.36,.20,.07),min(1.,rails+ticks+studs+bars*.7))*mix(.3,1.,alive);
	METALLIC = .5;
	ROUGHNESS = .5;
	EMISSION = vec3(.10,.055,.017)*(rails+ticks+studs)*alive;
	EMISSION += glow*bars*(.05+.72*share)*(1.-.4*wound*(.5+.5*sin(elapsed*7.)))*alive;
	EMISSION += (mix(light_of(tint),HIT,.8)*strike*.7*(bars+rails)+light_of(tint)*wave*1.3)*alive;
	ALPHA = band*mix(.62,1.,min(1.,rails+ticks+studs+bars));
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
