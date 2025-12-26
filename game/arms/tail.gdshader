shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// The light behind an arrow. UV.x runs from its feathers to the end, UV.y from edge to edge.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform int element = 0; // 1 to 5 of the 五行.

void fragment() {
	float d = abs(UV.y) / max(.05, 1. - UV.x);
	vec3 light = GOLD * exp(-d * d * 3.) + PALE * exp(-d * d * 18.) * (1. - smoothstep(0., .5, UV.x));
	vec4 c = glow(light, (1. - UV.x) * (1. - smoothstep(.8, 1., abs(UV.y))));
	ALBEDO = dye(c.rgb, element == 0 ? vec4(0.) : vec4(HUES[max(0, element - 1)], 1.));
	ALPHA = c.a;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
