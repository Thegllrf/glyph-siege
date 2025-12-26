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

float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}

float grain(vec2 p) {
	vec2 a = floor(p), w = smoothstep(vec2(0), vec2(1), fract(p));
	return mix(mix(hash(a), hash(a + vec2(1, 0)), w.x),
		mix(hash(a + vec2(0, 1)), hash(a + vec2(1, 1)), w.x), w.y);
}

void fragment() {
	vec2 plane = billet.xz + billet.y * vec2(.49, .86);
	float wear = grain(plane * 3.1) * .55 + grain(plane * 17.) * .45;
	float metal = step(.5, COLOR.a);
	float silk = step(.5, UV.y);
	float edge = abs(UV.y - 1.5) + UV.x * .08;
	float hem = silk * smoothstep(.36 - fwidth(edge), .36 + fwidth(edge), edge);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	float gold = step(.7, COLOR.r) * metal * (1. - silk);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	tint = mix(tint, vec3(.80, .42, .10), hem);
	ALBEDO = mix(ember * .25, tint * (.6 + wear * .8) + vec3(.16, .09, .05) * rim * (1. - silk), metal);
	METALLIC = metal * (1. - silk) * mix(.5, .82, gold);
	ROUGHNESS = mix(.42 + .25 * wear, .30, gold) + .3 * silk;
	float pulse = .82 + .18 * sin(clock * 4.0 - (billet.x + billet.z) * 2.2);
	EMISSION = ember * heat * pulse * (1. - metal)
		+ tint * (gold * .20 + silk * .30 + hem * .4)
		+ vec3(1., .75, .45) * flash * .30;
}
