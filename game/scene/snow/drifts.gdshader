shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// The floor of the valley: wind-blown snow, and the frozen river that leaves the board on both sides.
// Lit by hand from the hour, like the clouds of the first battlefield.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D billow : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 key : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform float lamp;
uniform float drift;
varying vec3 world;

float bend(float x) {
	return 7.*sin(x*.043)*smoothstep(17.,46.,abs(x));
}

float bed(vec2 p) {
	float h = textureLod(billow,p*.0105,2.).r*.72+textureLod(billow,p.yx*.027,1.).r*.28;
	float open = smoothstep(18.,42.,max(abs(p.x),-p.y));
	float river = smoothstep(7.,2.,abs(p.y-bend(p.x)));
	return (h-.55)*mix(1.6,6.,open)*(1.-river)-.8*river+pow(max(0.,abs(p.x)-30.)*.06,1.6)*6.;
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y += bed(world.xz);
	world.y += bed(world.xz);
}

void fragment() {
	vec2 p = world.xz;
	vec3 broad = texture(billow,p*.0105).rgb;
	vec3 small = texture(billow,p.yx*.047).rgb;
	// Ridges that the wind cuts across its way.
	vec3 cut = texture(grain,p*vec2(.026,.085)+broad.gb*.10).rgb;
	vec2 slope = (broad.gb-.5)*1.5+(small.bg-.5)*.7+vec2(cut.g-.5,cut.r-.5)*vec2(.34,.55);
	vec3 d = world-CAMERA_POSITION_WORLD;
	float far = length(d);
	float at = atan(d.x,-d.z);
	float night = step(sun_tint.r,moon_tint.r);
	vec2 orb = mix(sun.xy,moon.xy,night);
	vec3 tint = mix(light_of(sun_tint),light_of(moon_tint),night);
	vec3 n = normalize(vec3(-slope.x,1.1,-slope.y));
	vec3 toward = normalize(vec3(sin(orb.x)*1.2,.42,-cos(orb.x)*1.2));
	float lit = smoothstep(.20,.92,dot(n,toward));
	float away = smoothstep(18.,75.,far);
	vec3 air = light_of(mist);
	vec3 col = mix(light_of(shade)*1.1+air*.10,air*mix(.52,.80,away),lit*.75+.25*broad.r);
	col += (tint*.10+air*.12)*pow(lit,3.)*mix(.5,1.,away);

	// The river: dark ice, cracks, snow at the banks.
	float mid = abs(p.y-bend(p.x));
	float wide = 2.6+1.6*(broad.r-.5)+cut.r*1.2;
	float river = smoothstep(wide+.5,wide-.3,mid)*step(14.,abs(p.x));
	float split = 1.-smoothstep(.015,.075,texture(grain,p*.050).b);
	vec3 ice = mix(light_of(shade)*.55,air*.34,smoothstep(.4,.7,cut.r))+air*.30*split;
	ice += light_of(sky_low)*.16*away;
	col = mix(col,ice,river*.92);

	// Lamplight in front of the gate, and trodden snow on the way to it.
	vec2 g = (p-vec2(-7.,-43.))*vec2(.13,.085);
	col += vec3(1.,.42,.12)*lamp*(.22*exp(-dot(g,g)*2.2))*(.55+.6*lit);
	// Spindrift.
	float blow = smoothstep(.56,.78,texture(grain,p*vec2(.012,.050)-vec2(drift*.022,0.)).r);
	col = mix(col,air*mix(.75,1.0,away),blow*.35*smoothstep(10.,40.,far));
	float deep = smoothstep(55.,130.,far);
	col = mix(col,mix(air*.86,light_of(sky_low),.35)+tint*.08*exp(-abs(at-orb.x)*3.),deep*.85);
	ALBEDO = col;
	ALBEDO = shown(ALBEDO);
}
