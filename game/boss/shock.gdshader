shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled;
// A thin golden ring that runs outwards with progress 0 to 1, or inwards when it runs back.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float front = .08 + .9 * (1.0 - pow(1.0 - progress, 2.0));
	float d = front - r;
	float trail = step(0.0, d) * exp(-d * 9.0);
	float line = 1.0 - smoothstep(.0, .02, abs(d));
	ALBEDO = (vec3(1.0, .46, .10) * trail * .28 + vec3(1.0, .80, .42) * line) * (1.0 - progress * progress);
	ALBEDO = added(ALBEDO, 1.0);
}
