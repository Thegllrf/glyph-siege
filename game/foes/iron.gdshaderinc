// The paint of the whole army, laid on by blender/xuan/ranks.py. COLOR is the paint with its shadow,
// UV how metallic it is and how much it glows; whatever glows by more than a half is a lamp.

float hash(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 a = floor(p), w = smoothstep(vec3(0), vec3(1), fract(p));
	vec2 o = vec2(0, 1);
	return mix(mix(mix(hash(a), hash(a + o.yxx), w.x), mix(hash(a + o.xyx), hash(a + o.yyx), w.x), w.y),
		mix(mix(hash(a + o.xxy), hash(a + o.yxy), w.x), mix(hash(a + o.xyy), hash(a + o.yyy), w.x), w.y), w.z);
}

struct Iron {
	vec3 albedo;
	vec3 light;
	float metallic;
	float roughness;
	float lamp;
};

// `facing` is dot(NORMAL, VIEW).
Iron iron(vec3 at, vec3 color, vec2 finish, float facing) {
	Iron m;
	float wear = grain(at * 7.) * .6 + grain(at * 31.) * .4;
	m.lamp = step(.5, finish.y);
	float enamel = step(finish.x, .3) * (1. - m.lamp);
	float chip = enamel * smoothstep(.64, .68, wear);
	vec3 paint = mix(color * mix(.55, 1.25, wear), vec3(.03, .022, .02), chip * .9);
	// Dark iron would vanish on a dark board: its outline catches the fire.
	vec3 warm = vec3(.42, .15, .06) * pow(1. - max(0., facing), 3.) * (1. - enamel) * (1. - m.lamp);
	m.albedo = mix(paint + warm * .4, color * .3, m.lamp);
	m.metallic = mix(finish.x, .6, chip) * (1. - m.lamp);
	m.roughness = mix(.30, .62, wear);
	m.light = color * finish.y * (m.lamp * 1.7 + (1. - m.lamp) * (1. - chip)) + warm * .5;
	return m;
}
