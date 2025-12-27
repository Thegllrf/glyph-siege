shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, depth_draw_never, shadows_disabled;
// Stencils on the armour, worn like the paint below them.
#include "res://scene/renderer.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic;
uniform sampler2D tile : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 spot;
void vertex() { spot = VERTEX; }
uniform int only = 0;
void fragment() {
	if (only == 2) { discard; }
	vec2 q = spot.xy + spot.zy;
	float worn = texture(tile, q * 1.3).g * .55 + texture(tile, q * .37 + .2).r * .45;
	ALBEDO = shown(pow(COLOR.rgb, vec3(2.2)) * mix(.75, 1., worn));
	ALPHA = texture(sheet, UV).r * smoothstep(.80, .66, worn) * .94;
	ROUGHNESS = .62;
}
