shader_type spatial;
// COLOR is the metal, alpha 0 marks the parts that glow.
#include "res://scene/renderer.gdshaderinc"

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float metal = step(.5, COLOR.a);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	ALBEDO = tint + vec3(.10, .06, .05) * rim * metal;
	METALLIC = .4 * metal;
	ROUGHNESS = .4;
	EMISSION = tint * mix(1.9, .06, metal);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
