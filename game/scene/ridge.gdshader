shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Ink mountains. Each layer is a strip: dark along the ridge, washed out towards its foot.
// UV: length along the strip, depth below the ridge. UV2.x: 0 for the nearest layer, 1 for the last.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 mist : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 ink_near : source_color;
uniform vec3 ink_far : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform vec2 flash;
uniform float drift;
uniform float snow = 0.; // 1: white along the ridges and on the spurs that take light.
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float layer = UV2.x;
	vec3 d = normalize(world-CAMERA_POSITION_WORLD);
	vec2 at = vec2(atan(d.x,-d.z),d.y);
	float wash = texture(grain,vec2(UV.x*.009,UV.y*.006)+layer*3.7).r;
	// Dry brush: strokes that fall from the ridge and break up on the way.
	vec2 fall = vec2(UV.x*.024+wash*.12-UV.y*.004,UV.y*.011+layer*.3);
	float body = texture(grain,fall).r;
	float lee = texture(grain,fall+vec2(.012,-.004)).r;
	float brush = texture(grain,vec2(UV.x*.060+wash*.16,UV.y*.012+layer)).g;
	vec3 ink = mix(light_of(ink_near),light_of(ink_far),layer);
	// One flank of every spur takes light, the other stays ink.
	float relief = clamp(.5+(body-lee)*5.5,0.,1.);
	vec3 col = mix(ink*.55,mix(ink*1.35,light_of(mist),.10+.06*layer),relief*smoothstep(.30,.62,brush*.6+body*.4));
	col = mix(ink*.62,col,smoothstep(.0,2.6,UV.y));

	if (snow > 0.) {
		float cover = smoothstep(.30,.62,relief*.45+brush*.40+.34*exp(-UV.y*.22));
		vec3 cold = mix(light_of(mist)*1.15,light_of(ink_far)*1.4,.30+.40*(1.-relief));
		col = mix(col,cold,snow*cover*smoothstep(26.,5.,UV.y)*.85);
	}

	// The air burns a little around the sun and the moon.
	vec3 light = light_of(sun_tint)*exp(-length(at-sun.xy)*5.5)+light_of(moon_tint)*exp(-length(at-moon.xy)*6.);
	col += light*(.022+.045*layer+.05*exp(-UV.y*1.1));
	col += vec3(1.,.55,.42)*exp(-pow((at.x-flash.x)*3.2,2.))*flash.y*.10*layer;

	float roll = texture(grain,vec2(world.x*.0052+drift*.0021*(1.3-layer),world.y*.018+layer*1.9)).r;
	float foot = 1.-smoothstep(-7.,8.+9.*layer,world.y+(roll-.5)*20.);
	vec3 air = mix(light_of(mist),light_of(sky_low),.70*layer);
	col = mix(col,air,clamp(foot+.02+.52*layer*layer,0.,1.));
	ALBEDO = col;
	ALBEDO = shown(ALBEDO);
}
