// Machine work on the iron of the army: panel lines, edges worn to bare steel, slats.
// Include it after iron.gdshaderinc. `rim` comes from blender/xuan/army.py, in metres; `pixel` is the size
// of a pixel on the plate.
const float LINE = .038;	// How far a panel line lies inside the edge.

Iron plated(Iron m, vec3 at, vec3 bare, vec2 rim, float pixel, float finish) {
	float close = 1. - smoothstep(.006, .016, pixel);	// From far away a line would only flicker.
	if (finish > .95) {
		float slat = smoothstep(.30, .42, abs(fract(at.y * 17.) - .5));
		m.albedo = mix(vec3(.004), vec3(.10, .10, .11), slat * mix(.35, 1., close));
		m.roughness = .6;
		return m;
	}
	if (rim.y <= 0.) return m;
	float worn = smoothstep(max(.016, pixel * 1.4), .002, rim.x) * smoothstep(.30, .62, grain(at * 19.) * .6 + grain(at * 6.) * .4);
	float line = smoothstep(.0065, .003, abs(rim.x - LINE)) * step(LINE * 1.7, rim.y) * close;
	float stain = smoothstep(.45, .8, grain(at * vec3(9., 2.2, 9.))) * .45;
	m.albedo *= (1. - line * .85) * (1. - stain);
	m.albedo = mix(m.albedo, max(vec3(.40, .41, .44), bare * 1.5), worn * .75);
	m.light *= 1. - line;
	m.roughness = mix(m.roughness, .32, worn);
	return m;
}
