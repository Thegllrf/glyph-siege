shader_type sky;
// What polished stone and metal reflect: the colours of the hour without any detail.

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
	vec3 col = mix(mix(sky_low*.55,sky_mid*.7,smoothstep(.0,.16,up)),sky_top,smoothstep(.10,.55,up));
	// Behind the camera the sky is darker, which keeps the board calm in the high view.
	col *= mix(.55,1.,smoothstep(-.6,.6,-EYEDIR.z));
	col = mix(col,shade*.6,smoothstep(.02,-.25,uv.y));
	col += sun_tint*.11*exp(-length(uv-sun.xy)*4.);
	col += moon_tint*.13*exp(-length(uv-moon.xy)*4.);
	COLOR = col;
}
