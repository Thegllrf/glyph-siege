shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Towers, cliffs and the ruins of old characters. Lit by hand from the hour, sunk in mist below.
// COLOR.a is the share of lamp light. UV2.x lifts the level of the mist for things far away.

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
varying vec3 world;
varying vec3 facing;

void vertex() {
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
	vec3 base = COLOR.rgb*(.55+.95*rock*stain*2.);
	vec3 col = base*(shade*1.7+mist*(.16+.16*n.y));
	col += base*key*(.36*max(0.,dot(n,normalize(vec3(-.5,.62,.6)))));
	vec3 back = sun_tint*max(0.,dot(n,toward(sun)))*step(-.03,sun.y)+moon_tint*max(0.,dot(n,toward(moon)));
	col += (base*.75+.018)*back*.34;
	vec3 window = vec3(1.,.55,.20)*lamp*COLOR.a;
	float far = length(world-CAMERA_POSITION_WORLD);
	float roll = texture(grain,vec2(world.x*.0125+drift*.0042,world.y*.03)).r;
	float fog = 1.-smoothstep(-8.5,1.5,world.y-UV2.x+(roll-.5)*13.);
	fog = max(fog,.04+.40*smoothstep(40.,130.,far));
	vec3 air = mist+(sun_tint*exp(-abs(atan(world.x,-world.z)-sun.x)*4.)+moon_tint*exp(-abs(atan(world.x,-world.z)-moon.x)*4.))*.05;
	ALBEDO = mix(col*(1.-COLOR.a)+window,air,fog*(1.-.6*COLOR.a));
}
