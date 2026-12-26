shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// A disc of pale jade behind the mech on the title, lit like a moon, so that a dark body stands out.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	if (r > 1.) discard;
	float t = TIME*.006;
	float cloud = texture(grain,p*.21+vec2(t,.3)).r;
	float vein = 1.-abs(texture(grain,p*.33+cloud*.07).g*2.-1.);
	float seas = smoothstep(.38,.62,texture(grain,p*.16+vec2(.31,.62)).r);
	float glow = exp(-length(p-vec2(.10,-.16))*1.9);
	vec3 jade = mix(vec3(.006,.034,.034),vec3(.25,.47,.39),glow*(.16+.84*seas)*(.6+.8*cloud));
	jade += vec3(.10,.20,.17)*smoothstep(.93,1.,vein)*glow;
	// Rings of an old astrolabe, engraved.
	float lines = 0.;
	lines += 1.-smoothstep(.0025,.0055,abs(r-.62));
	lines += 1.-smoothstep(.0020,.0045,abs(r-.655));
	lines += (1.-smoothstep(.010,.014,abs(r-.80)))*step(.80,abs(sin(atan(p.y,p.x)*36.)));
	jade += vec3(.55,.36,.12)*lines*.35;
	ALBEDO = jade*(1.-.75*smoothstep(.72,1.,r));
	ALBEDO = shown(ALBEDO);
}
