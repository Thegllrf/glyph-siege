shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled, depth_draw_never;
// The sea of clouds. The lower sheet is solid, the upper one lets towers and rocks sink into it.
// Two layers of heaped clouds drift over each other. The sun or the moon lights them from low down.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D billow : filter_linear_mipmap, repeat_enable;
uniform bool upper;
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform vec2 flash;
uniform float drift;
varying vec3 world;

vec2 broad_at() {
	return world.xz*.0060+vec2(drift*.0011,-drift*.0005)+(upper ? vec2(.37,.11) : vec2(0.));
}

vec2 small_at() {
	return world.zx*.0150+vec2(-drift*.0009,drift*.0023);
}

// The sheets really rise and fall, or they would be flat lines from the low camera.
void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	float h = textureLod(billow,broad_at(),3.).r*.75+textureLod(billow,small_at(),3.).r*.25;
	float open = smoothstep(17.,34.,max(abs(world.x),-world.z));
	VERTEX.y += (h-.62)*mix(4.,upper ? 13. : 17.,open);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec3 broad = texture(billow,broad_at()).rgb;
	vec3 small = texture(billow,small_at()).rgb;
	float h = broad.r*.74+small.r*.26;
	vec2 slope = (broad.gb-.5)*1.35+(small.bg-.5)*.6;
	vec3 d = world-CAMERA_POSITION_WORLD;
	float far = length(d);
	float air = smoothstep(55.,150.,far);
	float at = atan(d.x,-d.z);

	float night = step(sun_tint.r,moon_tint.r);
	vec2 lamp = mix(sun.xy,moon.xy,night);
	vec3 tint = mix(light_of(sun_tint),light_of(moon_tint),night);
	vec3 normal = normalize(vec3(-slope.x,.42,-slope.y));
	vec3 toward = normalize(vec3(sin(lamp.x)*1.2,.55,-cos(lamp.x)*1.2));
	float lit = smoothstep(.10,.95,dot(normal,toward));
	float top = smoothstep(.34,.86,h);

	// Deep valleys, a body in the colour of the air, heads that catch the light. Close to the board they
	// stay dim, so that the eye stays on it.
	float away = smoothstep(18.,75.,far);
	vec3 col = mix(light_of(shade)*.60,light_of(mist)*mix(.40,.62,away),top);
	col = mix(col,light_of(mist)*mix(.66,1.05,away),lit*top*.75);
	col += tint*pow(lit,2.5)*top*(.050+.16*exp(-abs(at-lamp.x)*2.2))*mix(.28,1.,away);
	col = mix(col,mix(light_of(mist)*.86,light_of(sky_low),.35)+tint*.10*exp(-abs(at-lamp.x)*3.),air*.72);
	col += vec3(1.,.55,.42)*exp(-pow((at-flash.x)*3.,2.))*flash.y*lit*top*.22*smoothstep(40.,100.,far);
	ALBEDO = col;
	ALPHA = upper ? smoothstep(.52,.74,h)*.92*smoothstep(150.,90.,far) : 1.;
	ALBEDO = shown(ALBEDO);
}
