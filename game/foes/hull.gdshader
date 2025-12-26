shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One material for a whole machine: COLOR is the metal, alpha 0 marks a glowing part.
#include "res://foes/lacquer.gdshaderinc"
uniform float flash = 0.0;
varying vec3 billet;

void vertex() {
	billet = VERTEX;
}

void fragment() {
	float metal = step(.5, COLOR.a);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	Metal m = lacquer(COLOR.rgb, billet, 5., rim);
	vec3 ember = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(ember * .3, m.albedo, metal);
	METALLIC = m.metallic * metal;
	ROUGHNESS = m.roughness;
	EMISSION = mix(ember * 1.7, m.light, metal);
	EMISSION += flash * (vec3(1., .30, .12) * .55 + ALBEDO * .8);
}
