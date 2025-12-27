shader_type spatial;
// 拼装模型: the lords. COLOR is light, share of the element and whether it is a stroke.
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform float heat = 1.;
uniform float flash = 0.;
uniform float clock = 0.;
uniform int show = 0;
#include "res://scene/renderer.gdshaderinc"

void fragment() {
	if (show == 1 && COLOR.b < .5 || show == 2 && COLOR.b > .5) discard;
	vec3 paint = light_of(texture(colour, UV).rgb);
	vec3 finish = texture(orm, UV).rgb;
	ALBEDO = shown(paint);
	AO = finish.r;
	AO_LIGHT_AFFECT = .35;
	ROUGHNESS = finish.g;
	METALLIC = finish.b;
	// A blow lights the paint for a moment.
	float hit = max(0., heat - 1.8) * .8;
	EMISSION = shown(paint * COLOR.r * 1.35 * min(heat, 2.) + hit * paint * .5);
}
