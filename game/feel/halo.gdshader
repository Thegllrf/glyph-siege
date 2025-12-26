shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the mech, see core/arena.gd.
// The ring on the ground of a new level.
#include "res://scene/renderer.gdshaderinc"

uniform float age; // 0 to 1

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float reach = 0.94 * (1.0 - pow(1.0 - age, 3.0));
	float width = mix(0.09, 0.02, age);
	float ring = 1.0 - smoothstep(0.0, width, abs(r - reach));
	float ticks = (1.0 - smoothstep(0.0, 0.05, abs(r - reach * 0.78))) * step(0.5, fract(atan(p.y, p.x) / 6.28318 * 8.0));
	float power = (ring + 0.5 * ticks + 0.12 * smoothstep(reach - 0.5, reach, r) * step(r, reach)) * (1.0 - smoothstep(0.45, 1.0, age));
	ALPHA = clamp(power, 0.0, 1.0);
	ALBEDO = added(vec3(1.5, 0.9, 0.3), ALPHA);
}
