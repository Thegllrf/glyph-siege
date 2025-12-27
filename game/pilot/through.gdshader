shader_type spatial;
render_mode unshaded, depth_test_inverted, depth_draw_never, shadows_disabled, fog_disabled;
// The strokes of the player's character where something covers them. The machine itself, the core and
// the stone write 2 where they are visible, the strokes 1, so only the others let the strokes through.
// See arena.gd.
stencil_mode read, write, compare_greater, 1; // Only where it is 0.
#include "res://scene/renderer.gdshaderinc"
uniform sampler2D paint : source_color, filter_linear_mipmap; // Of the machine. Its dark parts do not count.
uniform sampler2D light : source_color, filter_linear_mipmap;
uniform vec3 jade : source_color = vec3(.70, .92, .88);
uniform float strength = .50;

void fragment() {
	vec3 skin = light_of(max(texture(paint, UV).rgb, texture(light, UV).rgb));
	if (max(skin.r, max(skin.g, skin.b)) < .25) discard;
	ALBEDO = shown(light_of(jade));
	ALPHA = strength;
}
