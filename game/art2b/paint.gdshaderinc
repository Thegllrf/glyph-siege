uniform sampler2D mask : hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D tile : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float grit = 1.0;	// Repeats of the tile per metre.
uniform float wear = .5;	// 0 fresh from the yard, 1 falling apart.
uniform float rusty = 0.;	// What is below the paint: 0 bright steel, 1 rust.
uniform float heat = 1.;
uniform float flash = 0.;
uniform float plates = .34;	// Height of one plate of the skin, in metres. Many small plates make a big machine.
uniform float mud = .55;	// How high the dust of the board has climbed, in metres.
uniform float pale = 0.;	// Ash on everything that looks up, so that a crowd is not one dark carpet.
uniform int only = 0;	// For the check: 1 only the strokes, 2 only what is no stroke.
varying float extra;
varying vec3 spot;
varying vec3 face;
varying float high;

// Plated skin: every square is cut once, and mostly a second time the other way, so no two plates are alike.
// x: distance to the next seam in metres, y: a number per plate, z: height in the plate.
float dice(vec2 p) { return fract(sin(dot(p, vec2(12.99, 78.23))) * 437.58); }
vec3 course(vec2 p, float size) {
	vec2 c = p / size;
	vec2 id = floor(c);
	vec2 f = c - id;
	float luck = dice(id);
	bool upright = luck < .5;
	if (upright) { f = f.yx; }
	float cut = .34 + .32 * fract(luck * 7.3);
	vec2 d = min(f, 1. - f);
	d.y = min(d.y, abs(f.y - cut));
	float side = step(cut, f.y);
	float again = dice(id + side * .37 + .19);
	float shift = .25 + .5 * fract(again * 5.1);
	if (again > .25) {
		d.x = min(d.x, abs(f.x - shift));
		side += 2. * step(shift, f.x);
	}
	return vec3(min(d.x, d.y) * size, dice(id + side * .21), upright ? f.x : f.y);
}

struct Metal { vec3 albedo; float rough; float metal; float ao; vec3 light; float relief; };

// The normal of a surface that carries a relief of this height, in metres. No tangents needed.
vec3 raised(vec3 n, vec3 p, float h) {
	vec3 px = dFdx(p), py = dFdy(p);
	vec3 a = cross(py, n), b = cross(n, px);
	float area = dot(px, a);
	return normalize(abs(area) * n - sign(area) * (dFdx(h) * a + dFdy(h) * b));
}

Metal metal(vec2 uv, vec4 ink, float facing) {
	vec3 a = abs(face);
	vec2 q = a.y > max(a.x, a.z) * 1.05 ? spot.xz : (a.x > a.z ? spot.zy : spot.xy);
	vec3 plate = course(q, plates);
	float near = length(fwidth(q)) * .7;
	float seam = (1. - smoothstep(.0025, .0045 + near, plate.x)) * min(1., .008 / near);
	q *= grit;
	vec4 big = texture(tile, q * .23 + .11);
	vec4 mid = texture(tile, q * .9 + .37);
	vec4 fine = texture(tile, q * 2.9 + .71);
	vec3 m = texture(mask, uv).rgb;
	vec3 paint = pow(ink.rgb, vec3(2.2));
	float lit = step(.9, ink.a);
	float rubber = step(.5, ink.a) - lit;
	float bare = step(.2, ink.a) - rubber - lit;
	float upward = max(0., face.y);

	float skin = 1. - clamp(bare + lit + rubber, 0., 1.);
	seam *= skin;
	// Worn edges, and a few scars in the middle of the plates.
	float hurt = m.g * .95 + seam * .10 + mid.g * .36 + fine.g * .20 + big.r * .26;
	float line = mix(1.12, .70, wear);
	float chip = smoothstep(line, line + .035, hurt);
	float primer = smoothstep(line - .085, line - .05, hurt);
	// Rain takes the dirt down the walls, the corners keep it.
	float run = smoothstep(.55, .95, mid.a) * smoothstep(.25, .75, big.r) * (1. - upward) * mix(.35, 1.5, plate.z);
	float dirt = clamp(smoothstep(.92, .35, m.b + (mid.r - .5) * .3) * .75 + run * .52 + seam * .22, 0., 1.);
	float soil = smoothstep(mud * 1.7, 0., high + (big.r - .5) * mud) * .42;

	vec3 coat = paint * mix(.80, 1.10, big.r) * mix(.93, 1.05, fine.b) * mix(1., mix(.88, 1.08, plate.y), skin);
	coat = mix(coat, vec3(dot(coat, vec3(.33))) * 1.12 + .012, .07 * upward + .08 * big.r);
	vec3 below = mix(vec3(.40, .41, .42), mix(vec3(.150, .052, .020), vec3(.34, .30, .27), step(.80, fine.g)), rusty);
	vec3 rim = mix(vec3(.075, .040, .026), vec3(.060, .022, .012), rusty);
	float rough = mix(.46, .64, mid.r) + .10 * (fine.b - .5) + .12 * (plate.y - .5);
	float shine = 0.;

	Metal r;
	// Where the paint of the enemy has given up: whole fields of rust, eaten from the edges inwards.
	float field = rusty * smoothstep(.52, .68, big.r * .62 + mid.g * .22 + m.g * .35 + (1. - m.b) * .30);
	vec3 oxide = mix(vec3(.060, .026, .015), vec3(.165, .066, .028), mid.r * .6 + fine.g * .4);
	coat = mix(coat, oxide, field * .9);
	rough = mix(rough, .85, field);
	// Soot in long veils.
	coat *= mix(1., .55, smoothstep(.35, .9, big.a * .5 + (1. - big.r) * .5) * .8);
	r.albedo = mix(coat, rim, primer * .85);
	r.albedo = mix(r.albedo, below, chip);
	shine = mix(shine, mix(.92, .35, rusty), chip);
	rough = mix(rough, mix(.36, .78, rusty), chip);
	// Bare steel: rubbed bright on the edges, brown in the corners.
	vec3 steel = paint * mix(.62, 1.05, mid.r) * mix(.85, 1.1, fine.b) * mix(1., 1.35, m.g);
	steel = mix(steel, vec3(.13, .055, .025), smoothstep(.55, .85, big.r * .5 + mid.g * .5) * mix(.08, .6, rusty));
	r.albedo = mix(r.albedo, steel, bare);
	shine = mix(shine, .82, bare);
	rough = mix(rough, mix(.30, .50, mid.r) + .15 * rusty, bare);
	r.albedo = mix(r.albedo, paint * mix(.8, 1.3, mid.r), rubber);
	shine *= 1. - rubber;
	rough = mix(rough, .86, rubber);

	vec3 grime = mix(vec3(.020, .017, .014), vec3(.026, .014, .009), rusty);
	r.albedo = mix(r.albedo, grime, dirt);
	r.albedo = mix(r.albedo, vec3(.088, .078, .066), soil);
	shine *= 1. - max(dirt, soil);
	rough = mix(rough, .92, max(dirt * .7, soil));
	r.albedo = mix(r.albedo, vec3(.37, .285, .225) * mix(.75, 1.15, mid.r), pale * smoothstep(.35, .95, upward) * mix(.55, 1., big.r) * skin);
	r.albedo *= mix(.55, 1., m.r) * (1. - lit);
	r.rough = rough;
	// Seams are cut in, chips are as deep as the paint is thick. Gone in the distance, where they would flicker.
	r.relief = -(.007 * (1. - smoothstep(.0, .011, plate.x)) * skin + .0035 * chip * (1. - lit)) * (1. - smoothstep(.004, .014, near));
	r.metal = shine * (1. - lit);
	r.ao = m.r;
	r.light = lit * paint * mix(vec3(.24, .15, .10), vec3(8.), pow(facing, 7.)) * heat + flash * (vec3(1., .42, .16) * .45 + r.albedo * .8);
	return r;
}
