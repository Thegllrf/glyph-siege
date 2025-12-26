shader_type sky;
// What polished stone and metal reflect: the colours of the hour without any detail.
#include "res://scene/renderer.gdshaderinc"

uniform vec3 sky_top : source_color;
uniform vec3 sky_mid : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 shade : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;

void sky() {
	vec2 uv = vec2(atan(EYEDIR.x,-EYEDIR.z),EYEDIR.y);
	float up = abs(uv.y);
	vec3 col = mix(mix(light_of(sky_low)*.55,light_of(sky_mid)*.7,smoothstep(.0,.16,up)),light_of(sky_top),smoothstep(.10,.55,up));
	// Behind the camera the sky is darker, which keeps the board calm in the high view.
	col *= mix(.55,1.,smoothstep(-.6,.6,-EYEDIR.z));
	col = mix(col,light_of(shade)*.6,smoothstep(.02,-.25,uv.y));
	col += light_of(sun_tint)*.11*exp(-length(uv-sun.xy)*4.);
	col += light_of(moon_tint)*.13*exp(-length(uv-moon.xy)*4.);
	COLOR = col;
	COLOR = shown(COLOR);
}
