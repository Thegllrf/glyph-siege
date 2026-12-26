// What the five elements are made of. blender/xuan/army.py paints them with a material number in UV.x.
// Include it after iron.gdshaderinc.
const float BARK = 2.;
const float STONE = 3.;
const float WATER = 4.;
const float FLAME = 5.;

// Loose parts: flames, leaves, rags. They stream behind a machine that walks.
vec3 drift(vec3 at, float time, float loose, float pace, float heading) {
	vec3 sway = vec3(sin(time * 7.1 + at.y * 5. + at.x * 3.), sin(time * 9.7 + at.x * 7. + at.z * 5.) * .6, cos(time * 6.3 + at.y * 4. + at.z * 3.));
	return sway * loose - vec3(sin(heading), 0., cos(heading)) * loose * pace * 1.2;
}

Iron element(vec3 at, vec3 color, vec2 finish, float time, float facing) {
	Iron m;
	float glow = step(.5, finish.y);
	m.lamp = glow;
	if (finish.x > FLAME - .5) {
		// Hotter tongues climb through it.
		float lick = grain(at * vec3(5., 3.5, 5.) - vec3(0., time * 3.2, 0.));
		vec3 fire = color * mix(.55, 1.5, lick) + vec3(.25, .10, .0) * smoothstep(.62, .85, lick);
		m.albedo = color * .25;
		m.light = fire * finish.y;
		m.metallic = 0.;
		m.roughness = .8;
	} else if (finish.x > WATER - .5) {
		float wave = sin(at.y * 9. + at.x * 5. - time * 3.4 + grain(at * 3. + time * .4) * 5.);
		vec3 crest = color * (.55 + .45 * smoothstep(.2, .95, wave));
		m.albedo = crest;
		m.light = (color * .35 * smoothstep(.55, 1., wave) + vec3(.35, .65, 1.) * .30 * pow(1. - max(0., facing), 2.5)) * (1. - glow) + color * finish.y * glow * 1.6;
		m.metallic = .1;
		m.roughness = .12;
	} else if (finish.x > STONE - .5) {
		float speck = grain(at * 11.) * .6 + grain(at * 43.) * .4;
		m.albedo = color * mix(.60, 1.30, speck);
		m.light = color * finish.y * glow * 1.7 + vec3(.30, .16, .05) * .22 * pow(1. - max(0., facing), 3.);
		m.metallic = 0.;
		m.roughness = .92;
	} else {
		float fibre = grain(at * vec3(17., 2.6, 17.)) * .7 + grain(at * vec3(41., 7., 41.)) * .3;
		m.albedo = color * mix(.45, 1.35, fibre);
		m.light = color * finish.y * glow * 1.7 + vec3(.10, .22, .05) * .22 * pow(1. - max(0., facing), 3.);
		m.metallic = 0.;
		m.roughness = .85;
	}
	return m;
}
