shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The board around the lost core: cracks run outwards, glow and go cold, and darkness follows them.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float age;
const float SIZE = 13.; // Half the width of the sheet in metres.

float hash(float n) {
	return fract(sin(n*91.7)*4375.5);
}

// Distance in metres to the nearest of n cracks that start at the centre.
float cracks(vec2 p, float r, float n, float seed) {
	float turn = atan(p.y,p.x+.0001)/TAU*n+n;
	float best = 9.;
	for (float k = -1.; k < 1.5; k += 1.) {
		float id = floor(turn)+k;
		float own = mod(id,n)+seed;
		float bent = (texture(grain,vec2(own*.173,r*.045)).r-.5)*1.5+(texture(grain,vec2(own*.31,r*.21)).g-.5)*.35;
		float at = id+.5+(hash(own)-.5)*.7+bent*smoothstep(0.,4.,r);
		best = min(best,abs(turn-at)*TAU/n*r);
	}
	return best;
}

void fragment() {
	vec2 p = (UV*2.-1.)*SIZE;
	float r = length(p);
	float front = 1.5+11.*(1.-exp(-age*3.6));
	float main = cracks(p,r,9.,0.);
	float fine = cracks(p,r,21.,40.)+.5*smoothstep(5.,2.6,r);
	float reach = 1.-smoothstep(front-2.5,front,r);
	float wide = mix(.085,.012,clamp(r/11.,0.,1.));
	float line = max(1.-smoothstep(wide*.5,wide,main),(1.-smoothstep(wide*.2,wide*.55,fine))*.8)*reach;
	float cold = max(exp(-max(0.,age-.25)*1.9),.20*smoothstep(8.,2.,r)); // Embers stay near the core.
	float heat = (exp(-main*5.)*.45+exp(-main*22.))*reach*cold*exp(-r*.16);
	float soot = (1.-smoothstep(2.,front,r))*.62*smoothstep(0.,.9,age)*smoothstep(.8,4.,r);
	vec3 ember = mix(vec3(1.,.10,.02),vec3(1.9,.62,.18),cold);
	float dark = clamp(max(soot,line*.95),0.,1.);
	float glow = clamp(heat+line*cold*1.2,0.,1.);
	ALPHA = clamp(dark+glow,0.,1.);
	ALBEDO = mix(vec3(.0015,.0025,.004),ember*1.5,clamp(glow/max(dark*.6+glow,.001),0.,1.));
	ALPHA = cover(ALBEDO,ALPHA);
	ALBEDO = shown(ALBEDO);
}
