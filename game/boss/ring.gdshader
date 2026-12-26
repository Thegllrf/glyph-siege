shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The whole board: red where the ring will burn, clear where the gap runs.
#include "res://scene/renderer.gdshaderinc"
uniform vec2 origin;
uniform float gap = 0.0;
uniform float half_gap = .42;
uniform float progress = 0.0;
uniform float radius = 0.0;
uniform float clock = 0.0;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = spot - origin;
	float r = length(p);
	float a = abs(mod(atan(p.y, p.x) - gap + PI, TAU) - PI);
	float inside = step(a, half_gap);
	float side = r * abs(sin(min(abs(a - half_gap), PI * .5)));
	float ahead = step(radius, r);
	float border = (1.0 - smoothstep(.05, .10, side)) * ahead;
	float ripple = smoothstep(.80, 1.0, fract(r * .32 - clock * 1.5));
	float red = (1.0 - inside) * ahead * (.045 + .035 * progress + .15 * ripple) * progress;
	float lane = inside * ahead * (.10 + .30 * smoothstep(.70, 1.0, fract(r * .4 - clock * 1.3))) * progress;
	float behind = radius - r;
	float band = (1.0 - inside) * step(.01, radius) * step(0.0, behind) * exp(-behind * 1.5);
	ALPHA = clamp(max(max(red, lane), max(border * progress, band)), 0.0, 1.0);
	vec3 calm = vec3(.16, 1.0, .74);
	ALBEDO = mix(mix(vec3(1.4, .10, .03), calm * .9, max(inside, border)), vec3(3.0, .9, .22), band);
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
