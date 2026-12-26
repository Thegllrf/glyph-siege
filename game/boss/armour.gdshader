shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;
// One material for every part. COLOR is the metal, alpha 0 marks the glowing groove.
// UV is (0, 0) on metal. On silk, x runs from the pole to the tip and y from 1 to 2 across.
uniform float heat = 1.0;
uniform float flash = 0.0;
uniform float clock = 0.0;
uniform vec3 ember : source_color = vec3(1.0, .03, .01);
varying vec3 billet;

void vertex() {
	billet = VERTEX;
	VERTEX.y += UV.x * .34 * sin(clock * 5.2 - UV.x * 5.0 + MODEL_MATRIX[3].x) - UV.x * .2;
}

#include "res://foes/lacquer.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

void fragment() {
	float metal = step(.5, COLOR.a);
	float silk = step(.5, UV.y);
	float edge = abs(UV.y - 1.5) + UV.x * .08;
	float hem = silk * smoothstep(.36 - fwidth(edge), .36 + fwidth(edge), edge);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	Metal m = lacquer(COLOR.rgb, billet, 3.1, rim * (1. - silk));
	vec3 cloth = mix(pow(COLOR.rgb, vec3(2.2)) * .25, vec3(.30, .09, .025), hem);
	ALBEDO = mix(light_of(ember) * .25, mix(m.albedo, cloth, silk), metal);
	METALLIC = metal * (1. - silk) * m.metallic;
	ROUGHNESS = mix(m.roughness, .75, silk);
	SPECULAR = .5 - .4 * silk;
	float pulse = .82 + .18 * sin(clock * 4.0 - (billet.x + billet.z) * 2.2);
	EMISSION = light_of(ember) * heat * pulse * (1. - metal)
		+ mix(m.light, cloth * .28, silk) * metal
		+ vec3(1., .36, .14) * flash * .06;
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
