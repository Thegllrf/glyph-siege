shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the mech, see core/arena.gd.
// A new level: a pillar of light, of which only the far half is drawn, so it stands behind the mech.
#include "res://scene/renderer.gdshaderinc"

uniform float age; // 0 to 1

float hash(float n) {
	return fract(sin(n * 91.7) * 437.5);
}

void vertex() {
	float wide = mix(0.55, 1.15, 1.0 - pow(1.0 - age, 3.0));
	VERTEX.xz *= wide;
	VERTEX.y *= smoothstep(0.0, 0.35, age);
}

void fragment() {
	float high = 1.0 - UV.y;
	float n = floor(UV.x * 56.0);
	float beam = 0.35 + 0.65 * pow(hash(n), 2.0);
	float edge = abs(fract(UV.x * 56.0) - 0.5) * 2.0;
	beam *= 1.0 - smoothstep(0.55, 1.0, edge);
	float dash = smoothstep(0.0, 0.5, fract(high * (1.0 + hash(n + 7.0)) - age * 2.6 + hash(n + 3.0)));
	float power = beam * (0.45 + 0.55 * dash) * pow(1.0 - high, 1.4) * smoothstep(0.0, 0.12, age) * (1.0 - smoothstep(0.5, 1.0, age));
	ALPHA = clamp(power, 0.0, 1.0);
	ALBEDO = added(mix(vec3(1.5, 0.82, 0.24), vec3(1.6, 1.4, 1.0), 1.0 - high), ALPHA);
}
