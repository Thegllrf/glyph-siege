shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the mech, see core/arena.gd.
// Two ribbons of light. The mesh only says which point a vertex belongs to, see trail.gd.
#include "res://scene/renderer.gdshaderinc"

const int LENGTH = 14;
uniform vec3 points[28]; // Two ribbons, the newest point first, in the world.
uniform vec3 tint; // In linear light.
uniform float power;
varying vec2 at; // along, across

void vertex() {
	int i = int(UV.x + 0.5);
	int first = int(UV2.x + 0.5) * LENGTH;
	vec3 here = points[first + i];
	vec3 way = points[first + max(i - 1, 0)] - points[first + min(i + 1, LENGTH - 1)];
	vec3 side = cross(way, CAMERA_POSITION_WORLD - here);
	at = vec2(UV.x / float(LENGTH - 1), UV.y);
	float wide = mix(0.17, 0.03, at.x);
	VERTEX = here + (dot(side, side) > 0.00001 ? normalize(side) * wide * UV.y : vec3(0.0));
}

void fragment() {
	float core = 1.0 - smoothstep(0.1, 0.45, abs(at.y));
	float soft = 1.0 - smoothstep(0.0, 1.0, abs(at.y));
	ALPHA = clamp(power * pow(1.0 - at.x, 1.6) * smoothstep(0.0, 0.08, at.x) * (0.45 * soft + 0.55 * core), 0.0, 1.0);
	ALBEDO = added(mix(tint * 1.3, vec3(1.3), 0.35 * core), ALPHA);
}
