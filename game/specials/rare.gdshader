shader_type spatial;
// The metal of the five rare machines. blender/xuan/rare.py says what the vertex channels mean: COLOR is the
// paint with its shadow, UV = (metallic, glow; above a half it is a lamp), UV2 = (number of the lamp, roughness).
// COLOR.a is 1 on metal and paint, less on wool and cloth: it says how firmly a point is held.
// Lamp 0 always shines, lamps from 1 shine up to `lamps`, a crack 10 + n shines when lamp n is out.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OWN uniform	// See foes/crowd.gd.
#else
#define OWN instance uniform
#endif
OWN float lamps = 4.;	// With a fraction the last one glimmers.
OWN float flash = 0.;
OWN float fluff = 0.;	// How far the wool of 鸡 stands out: COLOR.a falls from 1 to .2 along a strand.
varying vec3 spot;

#include "res://scene/renderer.gdshaderinc"

float hash(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 a = floor(p), w = smoothstep(vec3(0), vec3(1), fract(p));
	vec2 o = vec2(0, 1);
	return mix(mix(mix(hash(a), hash(a + o.yxx), w.x), mix(hash(a + o.xyx), hash(a + o.yyx), w.x), w.y),
		mix(mix(hash(a + o.xxy), hash(a + o.yxy), w.x), mix(hash(a + o.xyy), hash(a + o.yyy), w.x), w.y), w.z);
}

void vertex() {
	spot = VERTEX;
	float loose = (1. - COLOR.a) * 1.25;
	loose *= loose;
	vec3 sway = vec3(sin(TIME * 2.6 + VERTEX.y * 7.), cos(TIME * 2.1 + VERTEX.x * 6.) * .5, 0.) * .012;
	vec3 out_ = normalize(VERTEX + vec3(0., .001, .001));
	VERTEX += loose * (sway + fluff * (out_ * .16 + .07 * sin(TIME * 43. + VERTEX.yzx * 31.)));
}

void fragment() {
	float metal = UV.x, rough = UV2.y;
	float lamp = step(.5, UV.y);
	float number = floor(UV2.x + .5);
	float lit = number < .5 ? 1. : number > 10. ? clamp(number - 10. - lamps, 0., 1.) : clamp(lamps - number + 1., 0., 1.);
	// Brushed along one direction, worn in patches. Both fade before they get finer than a pixel.
	float near = 1. - smoothstep(.004, .016, fwidth(spot.y) + fwidth(spot.x));
	float brushed = grain(spot * vec3(9., 150., 9.)) * .6 + grain(spot * vec3(23., 310., 23.)) * .4 - .5;
	float worn = grain(spot * 5.5) * .6 + grain(spot * 19.) * .4;
	vec3 paint = COLOR.rgb * (1. + brushed * .55 * metal * near) * mix(.72, 1.18, worn);
	// The outline catches light, or black iron vanishes on the dark board.
	vec3 rim = (COLOR.rgb * .5 + vec3(.035, .024, .012)) * pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	ALBEDO = mix(paint, COLOR.rgb * mix(.06, .3, lit), lamp);
	float wool = step(COLOR.a, .995); // And cloth: no brushed metal; light creeps round it.
	ALBEDO = mix(ALBEDO, COLOR.rgb, wool);
	rim = mix(rim, COLOR.rgb * .42 * pow(1. - max(0., dot(NORMAL, VIEW)), 1.6), wool);
	METALLIC = metal * (1. - lamp);
	ROUGHNESS = clamp(rough + (brushed * .35 * near + (.5 - worn) * .3) * metal, .08, 1.);
	SPECULAR = .5 * (1. - wool);
	EMISSION = COLOR.rgb * UV.y * mix(1., 1.7 * lit, lamp) + rim * (1. - lamp);
	EMISSION += flash * (vec3(1., .82, .55) * .16 + ALBEDO * .7);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	ALBEDO *= 1. - .34 * wool; // It burns out bright yellow.
	EMISSION *= 1. - .5 * wool;
#endif
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
