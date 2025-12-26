shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// progress 0 to 1: scales light up along the way that the dragon will take. Behind it the strip burns, up to 2 it goes out.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;
uniform float passed = -1.0;
uniform float length = 10.0;
uniform float clock = 0.0;
const float HALF = 1.5;
varying vec2 at;
varying vec2 spot;

void vertex() {
	at = VERTEX.xz;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	// A pointed end shows where the flight stops.
	float side = abs(at.y) / HALF;
	float tip = at.x + side * 1.1 - length - 1.1;
	if (max(abs(spot.x), abs(spot.y)) > 14.15 || tip > 0. || at.x < side * 1.1 - .2) {
		discard;
	}
	float fill = min(progress, 1.);
	float burn = clamp(progress - 1., 0., 1.);
	float aa = fwidth(side);
	float rim = max(smoothstep(.91 - aa, .91, side), smoothstep(-.16, -.12, tip));
	// Overlapping scales that run to the end.
	vec2 cell = vec2(at.x * 1.15 - clock * 3.2, at.y * 1.3 + .5);
	cell.y += .5 * mod(floor(cell.x), 2.);
	vec2 in_cell = vec2(fract(cell.x), fract(cell.y) - .5);
	float bow = in_cell.x - 1. + 2.4 * in_cell.y * in_cell.y;
	float scale = smoothstep(-.30, -.24, bow) * (1. - smoothstep(-.10, -.04, bow));
	float reach = step(at.x, (length + 1.1) * fill * 1.05);
	float warn = max(rim, .10 + reach * (.14 + .16 * fill) + scale * (.10 + .34 * fill * reach));
	float behind = step(at.x, passed + 1.);
	float ash = (1. - burn) * (1. - side * side * .7);
	ALPHA = mix(min(warn, 1.) * (1. - burn), ash * .75, behind);
	vec3 red = vec3(1., .07, .02);
	vec3 mark = red * 1.4 + vec3(1., .40, .08) * rim * .7;
	vec3 embers = mix(red * .8, vec3(1.2, .36, .06), exp(-max(0., passed - at.x) * .35)) + vec3(.7, .28, .06) * exp(-side * side * 14.) * (1. - burn) * .5;
	ALBEDO = mix(mark, embers, behind);
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
