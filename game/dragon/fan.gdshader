shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The fan of the breath. UV.x runs from edge to edge, UV.y from near to far. progress 0 to 1: the warning fills it
// from the edge at which the fire begins; then `swept` is how far the fire has come, and up to 2 the board cools.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;
uniform float swept = -1.0;
uniform float way = 1.0;
uniform float clock = 0.0;
varying vec2 spot;

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (max(abs(spot.x), abs(spot.y)) > 14.15) {
		discard;
	}
	float turn = way > 0. ? UV.x : 1. - UV.x;
	float far = mix(3.2, 17., UV.y);
	float fill = min(progress, 1.);
	float burn = clamp(progress - 1., 0., 1.);
	float edge = min(UV.x, 1. - UV.x) * 1.32 * far; // Metres to the closer edge.
	float aa = fwidth(edge);
	float rim = max(1. - smoothstep(.13, .13 + aa, edge), 1. - smoothstep(.10, .14, (far - 3.2)));
	// Arrow heads run round with the fire.
	float chevron = fract(turn * 5. - clock * 1.5 - abs(fract(far * .28) - .5) * .5);
	float arrows = smoothstep(0., .05, chevron) * (1. - smoothstep(.26, .32, chevron));
	float front = step(turn, fill);
	float warn = max(rim, .06 + front * (.08 + .10 * fill) + arrows * (.07 + .15 * fill));
	float behind = step(turn, swept);
	float heat = exp(-max(0., swept - turn) * 5.);
	ALPHA = mix(min(warn, 1.), .16 + .54 * heat, behind) * (1. - burn);
	vec3 red = vec3(1., .07, .02);
	ALBEDO = mix(red * 1.4 + vec3(1., .40, .08) * rim * .7, mix(red * .8, vec3(1.3, .40, .07), heat), behind);
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
