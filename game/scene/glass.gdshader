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
	// 拼装模型: a photographer's lights, seen only in the paint: one wide soft box above, a strip on each side.
	vec3 e = EYEDIR;
	vec2 up_ = e.xz / max(.05, e.y);
	float roof = smoothstep(.03, .10, e.y) * smoothstep(1.25, .85, abs(up_.x + .35)) * smoothstep(.75, .45, abs(up_.y - .35));
	vec2 left = e.zy / max(.05, -e.x);
	float strip = step(.05, -e.x) * smoothstep(.42, .30, abs(left.x - .55)) * smoothstep(.95, .75, abs(left.y - .55));
	vec2 right = e.zy / max(.05, e.x);
	float cold = step(.05, e.x) * smoothstep(.36, .24, abs(right.x + .45)) * smoothstep(1.1, .9, abs(right.y - .6));
	col = col * 1.6 + vec3(.075, .090, .105) * smoothstep(-.5, .7, e.y);
	col += vec3(2.3, 2.15, 1.95) * roof + vec3(.95, .90, .82) * strip + vec3(.70, 1.0, 1.25) * cold;
	col += vec3(.050, .055, .055) * smoothstep(.05, -.4, e.y);	// What the board throws back.
	COLOR = col;
	COLOR = shown(COLOR);
}
