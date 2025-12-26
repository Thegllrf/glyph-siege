shader_type spatial;
// The light enamel of the five rare forms. blender/xuan/rare.py says what the vertex channels mean:
// COLOR is the paint with its shadow, UV how metallic it is and how much it glows (above a half it is a
// lamp), UV2.x the number of the lamp from 1, or 0 for a light that always shines.
instance uniform float lamps = 4.;	// Lamps up to this number are lit, with a fraction the last one glimmers.
instance uniform float flash = 0.;
varying vec3 spot;

#include "res://scene/renderer.gdshaderinc"

float hash(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec3 paint = COLOR.rgb * (.90 + .16 * hash(floor(spot * 9.) + 4.));
	float lamp = step(.5, UV.y);
	float number = floor(UV2.x + .5);
	float lit = number < .5 ? 1. : clamp(lamps - number + 1., 0., 1.);
	// The outline catches light in the colour of the paint, or the dark parts vanish on the dark board.
	vec3 rim = (paint * .7 + .02) * pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	ALBEDO = mix(paint, COLOR.rgb * mix(.10, .3, lit), lamp);
	METALLIC = UV.x * (1. - lamp);
	ROUGHNESS = mix(.42, .25, UV.x);
	SPECULAR = .5;
	EMISSION = COLOR.rgb * UV.y * mix(1., 1.7 * lit, lamp) + rim * (1. - lamp);
	EMISSION += flash * (vec3(1., .82, .55) * .22 + ALBEDO * .7);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
