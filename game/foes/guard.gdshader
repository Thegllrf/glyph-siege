shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never, blend_add;
// Cold sparks run along the armour. Nothing else on an enemy is this colour.
#include "res://scene/renderer.gdshaderinc"
void fragment() {
	float ends = smoothstep(0., .12, UV.x) * smoothstep(0., .12, 1. - UV.x);
	float rim = smoothstep(.80, .92, UV.y) + smoothstep(.10, .02, UV.y) * .5;
	float ribs = smoothstep(.36, .46, abs(fract(UV.x * 7.) - .5));
	ALBEDO = vec3(.35, .74, 1.) * (.10 + rim * .8 + ribs * .45);
	ALPHA = ends;
	ALBEDO = added(ALBEDO, ALPHA);
}
