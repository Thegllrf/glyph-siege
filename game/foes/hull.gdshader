shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One material for a whole machine: COLOR is the metal, alpha 0 marks a glowing part.
uniform float flash = 0.0;

void fragment() {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float metal = step(.5, COLOR.a);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	// Red plates light themselves a little, so the character stays readable in the shade.
	float red = metal * smoothstep(.15, .45, tint.r - tint.g);
	ALBEDO = tint * mix(.35, 1., metal) + vec3(.07, .06, .06) * rim * metal;
	METALLIC = .42 * metal;
	ROUGHNESS = .42;
	EMISSION = tint * (1. - metal) * 1.25 + tint * red * .5;
	EMISSION += flash * (vec3(1., .30, .12) * .55 + tint * .8);
}
