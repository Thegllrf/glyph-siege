shader_type spatial;
// The modules over the shoulders, the crescents and the arrows: obsidian, jade and gold as 卒 wears them.
// COLOR is the paint with its shadow, UV metallic and glow, see blender/xuan/ranks.py.
stencil_mode write, 2; // The character of the mech does not shine through it.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OWN uniform	// See foes/crowd.gd.
#else
#define OWN instance uniform
#endif
OWN float heat = 0.;	// 1: it has just fired.

#include "res://scene/renderer.gdshaderinc"

void fragment() {
	float lamp = step(.5, UV.y);
	// Small and dark over a dark board: the outline is bright.
	vec3 rim = vec3(.05, .42, .34) * pow(1. - max(0., dot(NORMAL, VIEW)), 2.5) * (1. - lamp);
	ALBEDO = shown(COLOR.rgb * mix(1.15, .3, lamp) + rim * .4);
	METALLIC = UV.x * (1. - lamp);
	ROUGHNESS = .34;
	EMISSION = shown(COLOR.rgb * (UV.y * (1. + lamp * (.15 + 1.6 * heat)) + .06) + rim * (.6 + heat));
}
