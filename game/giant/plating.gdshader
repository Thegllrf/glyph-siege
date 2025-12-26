shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One material for a whole part: COLOR is the metal, alpha 0 marks the glowing seam.
uniform float heat = 1.0;
uniform vec3 ember : source_color = vec3(1.0, .022, .006);
varying vec3 billet;

void vertex() {
	billet = VERTEX;
}

#include "res://foes/lacquer.gdshaderinc"

void fragment() {
	float metal = step(.5, COLOR.a);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	Metal m = lacquer(COLOR.rgb, billet, 3.1, rim);
	ALBEDO = mix(ember * .25, m.albedo, metal);
	METALLIC = m.metallic * metal;
	ROUGHNESS = m.roughness;
	EMISSION = mix(ember * heat, m.light, metal);
}
