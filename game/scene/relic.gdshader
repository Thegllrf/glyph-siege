shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Towers, cliffs and the ruins of old characters. Lit by hand from the hour, sunk in mist below.
// COLOR.a is the share of lamp light. UV.x: snow or metal, without cracks. UV2.y: 1 swings on a chain, 2 is a flame or
// molten metal that runs down, UV2.x says how much it flutters.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform vec3 key : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform float lamp;
uniform float drift;
uniform float clock;
uniform float under = 0.; // 1: the light comes up from below.
varying vec3 world;
varying vec3 facing;

void vertex() {
	if (UV2.y > 1.5) {
		VERTEX.x += UV2.x*(.42*sin(clock*5.1+VERTEX.y*1.3+VERTEX.x)+.25*sin(clock*8.3+VERTEX.y*2.1));
		VERTEX.y += UV2.x*.55*sin(clock*6.7+VERTEX.x*2.);
	} else if (UV2.y > .5) {
		VERTEX.x += (30.-VERTEX.y)*.016*sin(clock*.34+UV2.x*6.3);
		VERTEX.z += (30.-VERTEX.y)*.009*sin(clock*.27+UV2.x*9.1);
	}
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	facing = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

vec3 toward(vec3 orb) {
	return normalize(vec3(sin(orb.x),orb.y+.35,-cos(orb.x)));
}

void fragment() {
	vec3 n = normalize(facing)*(FRONT_FACING ? 1. : -1.);
	float rock = texture(grain,(world.xz*vec2(.031,.027)+world.y*vec2(.012,.043))).g;
	float stain = texture(grain,vec2(world.x*.021+world.z*.017,world.y*.0075)).r;
	vec3 base = COLOR.rgb*COLOR.rgb*(.35+1.5*rock*stain*2.);
	float crack = texture(grain,vec2(world.x*.036+world.z*.021,world.y*.036)+rock*.05).b;
	base *= mix(mix(.45,1.,smoothstep(.03,.12,crack)),1.15-.35*rock,UV.x)*(1.-COLOR.a);
	vec3 col = base*(light_of(shade)*3.2+light_of(mist)*(.55+.45*mix(n.y,-n.y,under)));
	col += base*light_of(key)*.55*max(0.,dot(n,normalize(vec3(-.6,.62,.5))));
	vec3 back = light_of(sun_tint)*max(0.,dot(n,toward(sun)))*step(-.03,sun.y)+light_of(moon_tint)*max(0.,dot(n,toward(moon)));
	col += (base+.020)*back*.55;
	vec3 window = vec3(1.,.40,.10)*lamp*COLOR.a;
	if (UV2.y > 1.5) {
		float run = texture(grain,vec2((world.x+world.z)*.16,world.y*.035+clock*mix(-.30,.22,under))).r;
		window = COLOR.rgb*COLOR.rgb*COLOR.rgb*lamp*mix(.75,1.9,smoothstep(.30,.68,run))*mix(1.,.45,min(1.,UV2.x*.6));
	}
	float far = length(world-CAMERA_POSITION_WORLD);
	float roll = texture(grain,vec2(world.x*.0125+drift*.0042,world.y*.03)).r;
	float fog = 1.-smoothstep(-9.,3.5,world.y+(roll-.5)*15.);
	fog = max(fog,.02+.34*smoothstep(35.,120.,far));
	// Deep down it is the colour of the clouds, further up that of the air.
	vec3 air = mix(mix(light_of(shade),light_of(mist),.62),light_of(mist),smoothstep(-9.,1.,world.y))+(light_of(sun_tint)*exp(-abs(atan(world.x,-world.z)-sun.x)*4.)+light_of(moon_tint)*exp(-abs(atan(world.x,-world.z)-moon.x)*4.))*.05;
	ALBEDO = mix(col+window,air,fog*(1.-.8*COLOR.a));
	ALBEDO = shown(ALBEDO);
}
