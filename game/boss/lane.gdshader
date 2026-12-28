shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// progress 0 to 1: the strip fills from its middle line. 1 to 2: it burns out.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;
uniform float clock = 0.0;
uniform float way = 1.0;
uniform float board = 14.15; // Half its width, nothing burns beyond it.
varying vec2 at;
varying vec2 spot;

void vertex() {
	at = VERTEX.xz;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	if (max(abs(spot.x), abs(spot.y)) > board) {
		discard;
	}
	float side = abs(at.y) / 1.1;
	float fill = min(progress, 1.0);
	float burn = clamp(progress - 1.0, 0.0, 1.0);
	float aa = fwidth(side);
	float rail = smoothstep(.90 - aa, .90, side);
	float body = 1.0 - smoothstep(fill - aa, fill + aa, side);
	// Arrow heads run the way the chariot will come.
	float chevron = fract(at.x * way * .5 + side * .55 - clock * 2.6);
	float arrows = smoothstep(.0, .04, chevron) * (1.0 - smoothstep(.22, .26, chevron)) * step(side, .86);
	float warn = max(rail, max(.10, body * (.20 + .22 * fill)) + arrows * (.16 + .24 * fill));
	ALPHA = mix(min(warn, 1.0), (1.0 - burn) * (1.0 - side * side * .6), step(1.0, progress));
	vec3 red = vec3(1.0, .07, .02);
	ALBEDO = mix(red * 1.4 + vec3(1.0, .45, .10) * rail * .7, mix(vec3(1.5, .55, .12), red, min(1.0, burn * 1.6)) + vec3(1.2, 1.0, .7) * exp(-side * side * 26.0) * (1.0 - burn), step(1.0, progress));
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
