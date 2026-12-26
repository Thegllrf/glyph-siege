shader_type spatial;
render_mode blend_add, unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Thin shell, drawn only while a strike flashes.
#include "res://scene/renderer.gdshaderinc"

uniform vec3 tint : source_color;
uniform float strike;
varying float h;

void vertex() {
	h = VERTEX.y/1.35;
}

void fragment() {
	float rim = pow(1.-abs(dot(NORMAL,VIEW)),2.6);
	float front = 1.-strike;
	float wave = exp(-abs(h-front*1.1)*14.);
	vec3 glow = mix(light_of(tint),vec3(1.,.19,.11),.8);
	ALBEDO = glow*(rim*1.2+wave*.7+.05)*strike*strike;
	ALBEDO = added(ALBEDO, 1.0);
}
