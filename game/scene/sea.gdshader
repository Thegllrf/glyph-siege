shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// The sea of clouds. The lower sheet is solid, the upper one lets towers and rocks sink into it.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool upper;
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform vec2 flash;
uniform float drift;
varying vec3 world;


float billow(vec2 q, float t) {
	float bend = texture(grain,q*.31+vec2(-t*.4,t*.2)).r;
	return texture(grain,q+vec2(t,0.)+bend*.21).r*.66+texture(grain,q*2.7+vec2(t*1.7,-t*.5)+bend*.33).r*.34;
}

vec2 place() {
	return upper ? world.xz*vec2(.0142,.0223)+vec2(.37,.11) : world.xz*vec2(.0105,.0165);
}

// The sheets really rise and fall, or they would be flat lines from the low camera.
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec2 q = place();
	float t = drift*(upper ? .0046 : .0028);
	float bend = textureLod(grain,q*.31+vec2(-t*.4,t*.2),4.).r;
	float h = textureLod(grain,q+vec2(t,0.)+bend*.21,4.).r;
	float open = smoothstep(17.,34.,max(abs(world.x),-world.z));
	VERTEX.y += (h-.5)*mix(4.,upper ? 15. : 20.,open);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 q = place();
	float t = drift*(upper ? .0046 : .0028);
	float h = billow(q,t);
	vec3 d = world-CAMERA_POSITION_WORLD;
	float far = length(d);
	vec2 at = vec2(atan(d.x,-d.z),d.y/far);
	vec2 lamp = mix(sun.xy,moon.xy,step(sun_tint.r,moon_tint.r));
	vec2 toward = vec2(sin(lamp.x),-cos(lamp.x));
	float lee = billow(q+toward*vec2(.0105,.0165)*2.6,t);
	float lit = clamp(.5+(h-lee)*3.4,0.,1.);
	float deep = smoothstep(.30,.62,h);
	vec3 col = mix(shade,mist,clamp(.26+.42*lit*(.4+.6*deep)+.28*deep+smoothstep(80.,170.,far)*.4,0.,1.));
	vec3 glow = sun_tint*exp(-abs(at.x-sun.x)*3.2)+moon_tint*exp(-abs(at.x-moon.x)*3.6);
	col += glow*lit*.16*smoothstep(12.,70.,far);
	col += vec3(1.,.55,.42)*exp(-pow((at.x-flash.x)*3.,2.))*flash.y*lit*.22*smoothstep(40.,100.,far);
	ALBEDO = col;
	ALPHA = upper ? smoothstep(.40,.66,h)*.85*smoothstep(150.,90.,far) : 1.;
}
