shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light of a lamp in the dust. A plain cone: bright at the lamp, soft at the rim, gone at the end.
#include "res://scene/renderer.gdshaderinc"
uniform vec3 tint = vec3(1., .90, .70);
uniform float power = .2;
uniform float reach = 6.;
varying float along;
void vertex() { along = .5 - VERTEX.y / reach; }
void fragment() {
	float edge = pow(abs(dot(normalize(NORMAL), VIEW)), 1.6);
	float a = power * edge * pow(max(0., 1. - along), 2.2) * smoothstep(0., .02, along);
	ALBEDO = added(tint, a);
	ALPHA = a;
}
