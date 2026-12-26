shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// Ink mountains. Each layer is a strip: dark along the ridge, washed out towards its foot.
// UV: length along the strip, depth below the ridge. UV2.x: 0 for the nearest layer, 1 for the last.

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
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	float layer = UV2.x;
	vec3 d = normalize(world-CAMERA_POSITION_WORLD);
	vec2 at = vec2(atan(d.x,-d.z),d.y);
	float wash = texture(grain,vec2(UV.x*.011,UV.y*.007)+layer*3.7).r;
	// Dry brush: strokes that fall from the ridge and break up on the way.
	float brush = texture(grain,vec2(UV.x*.085+wash*.10,UV.y*.013+layer)).g;
	float cut = texture(grain,vec2(UV.x*.034-UV.y*.012,UV.y*.026+layer*.3)).r;
	vec3 ink = mix(ink_near,ink_far,layer);
	float dark = smoothstep(.36,.66,brush*.55+cut*.45);
	vec3 col = mix(ink*.60,mix(ink,mist,.13+.10*layer),dark);
	col = mix(ink*.55,col,smoothstep(.0,3.5,UV.y));

	// The air burns a little around the sun and the moon.
	vec3 light = sun_tint*exp(-length(at-sun.xy)*5.5)+moon_tint*exp(-length(at-moon.xy)*6.);
	col += light*(.022+.045*layer+.05*exp(-UV.y*1.1));
	col += vec3(1.,.55,.42)*exp(-pow((at.x-flash.x)*3.2,2.))*flash.y*.10*layer;

	float roll = texture(grain,vec2(world.x*.0052+drift*.0021*(1.3-layer),world.y*.018+layer*1.9)).r;
	float foot = 1.-smoothstep(-8.,7.+8.*layer,world.y+(roll-.5)*19.);
	vec3 air = mix(mist,sky_low,.55*layer);
	col = mix(col,air,clamp(foot+.04+.36*layer*layer,0.,1.));
	ALBEDO = col;
}
