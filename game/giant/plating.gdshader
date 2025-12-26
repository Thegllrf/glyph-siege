shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// One material for a whole part: COLOR is the metal, alpha 0 marks the glowing seam.
uniform float heat = 1.0;
uniform vec3 ember : source_color = vec3(1.0, .022, .006);
varying vec3 billet;

void vertex() {
	billet = VERTEX;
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
	float wear = grain(plane * 3.1) * .5 + grain(plane * 17.) * .32 + grain(plane * 90.) * .18;
	float metal = step(.5, COLOR.a);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = mix(ember * .25, tint * (.55 + wear) + vec3(.10, .085, .07) * rim, metal);
	METALLIC = .55 * metal;
	ROUGHNESS = .42 + .25 * wear;
	EMISSION = ember * heat * (1. - metal);
}
