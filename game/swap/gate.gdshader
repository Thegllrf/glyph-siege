shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// The lit rim of the hatch, and the wave over the ground when the new machine is complete.
#include "res://fx/common.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

uniform float open = 0.0; // 0 to 1
uniform float shock = 1.0; // How far the wave has run.
uniform float reach = 3.0; // Half the size of the quad, in metres.

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * reach;
	float r = length(p);
	float a = atan(p.y, p.x);
	float rim = 1.95 * open;
	float edge = exp(-pow((r - rim) * 26.0, 2.0)) * open;
	float teeth = step(0.55, fract(a * 7.6394 - open)) * exp(-pow((r - rim - 0.12) * 24.0, 2.0)) * open;
	vec3 c = JADE * 0.7 * teeth + mix(JADE, PALE, 0.4) * edge;
	float run = exp(-pow((r - 1.2 - 1.7 * shock) * mix(9.0, 16.0, shock), 2.0)) * (1.0 - shock) * (1.0 - shock);
	c += mix(JADE, PALE, 0.5) * run * 0.9;
	ALBEDO = added(c, 1.0);
	ALPHA = dimmed(0.4 * run);
}
