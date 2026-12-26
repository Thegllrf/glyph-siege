// The metal of the cinnabar army. The vertex colour says what a face is made of:
// dark iron and black lacquer, worn edges, cinnabar enamel (much redder than green), aged gold.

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

struct Metal {
	vec3 albedo;
	vec3 light;
	float metallic;
	float roughness;
};

// `size` is the grain per metre: bigger machines have finer chips.
Metal lacquer(vec3 color, vec3 place, float size, float rim) {
	vec3 tint = pow(color, vec3(2.2));
	float enamel = smoothstep(.10, .22, tint.r - tint.g * 2.2);
	float gold = smoothstep(.10, .20, tint.r - tint.b * 3.) * (1. - enamel);
	vec2 plane = place.xz + place.y * vec2(.49, .86);
	float wear = grain(plane * size) * .55 + grain(plane * size * 5.3) * .45;
	// Chips in the enamel show the iron under it.
	float chip = enamel * smoothstep(.70, .76, wear);
	Metal m;
	m.albedo = tint * mix(.55 + wear, .78 + .4 * wear, enamel);
	m.albedo = mix(m.albedo, vec3(.05, .035, .035), chip * .85) + vec3(.13, .07, .05) * rim;
	m.metallic = mix(.62, .10, enamel) + .2 * gold;
	m.roughness = mix(.34 + .30 * wear, .24 + .20 * wear, enamel);
	m.light = tint * enamel * (1. - chip) * .26 + tint * gold * .06;
	return m;
}
