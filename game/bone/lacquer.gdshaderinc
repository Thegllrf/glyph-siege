// One paint shop for both armies: car lacquer with a clear coat over a steel bone, polished edges, light in the joints.
// The clear coat reflects a small studio that is written here, so it looks the same in every renderer and costs no texture.
// UV.x is the paint, UV.y the way along the stroke, UV2.x the way across a plate, half of it is the middle.
// COLOR: occlusion, length of the plate / 8, its half width, and 0 for what lies below a knee. UV2.y: below 10 a stroke, from 10 on a joint, a wheel, a blade.
#include "res://scene/renderer.gdshaderinc"
uniform vec3 face : source_color = vec3(.74, .93, .87);   // Lacquer that looks at you.
uniform vec3 candy : source_color = vec3(.02, .50, .44);  // The same lacquer on the flanks and at a flat angle.
uniform vec3 second : source_color = vec3(.14, .65, .55); // The lower layer of the armour.
uniform vec3 flank : source_color = vec3(.01, .25, .23);
uniform vec3 cut : source_color = vec3(.93, .95, .90);    // Polished edge.
uniform vec3 shell : source_color = vec3(.02, .16, .15);
uniform vec3 light : source_color = vec3(.20, 1., .84);
uniform vec3 heart : source_color = vec3(.80, 1., .95);
uniform float power = 2.6;
uniform float coat = 1.;
uniform float flash = 0.;
uniform float strike = 0.;      // 0..1, light runs along the strokes and the joints flare.
uniform float reach = 2.4;      // Height of the machine: it darkens towards the ground.
uniform int only = 0;           // 1 strokes, 2 all the rest.
uniform float legs = 0.;        // The small ones: how far the legs swing.
uniform float tempo = 9.;
uniform float fill = 0.;        // Light on the faces that look at the player: the character is brighter than its flanks.
uniform float dusk = .62;       // The warm horizon in the lacquer. On green too much of it turns khaki.
uniform float trim = .55;       // How far the second tone leaves the first.
uniform float scuff = .5;       // Rubbed edges.
uniform float seam = .8;        // How bright the lit seams across the plates are.
uniform float wear = 0.;        // Scratches and soot of an old machine.
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float heat = 1.;
instance uniform vec4 own_act = vec4(0., 0., 0., 0.);
instance uniform vec4 own_knee = vec4(0., 0., 0., 0.); // Where the knee is (y, z), and how far it bends.
instance uniform vec3 own_gait = vec3(1., 0., 0.);
varying vec3 spot;
varying flat float seed;
varying flat vec4 act;

void vertex() {
	act = own_act;
	if (COLOR.a < .5) {
		float c = cos(own_knee.z), s = sin(own_knee.z);
		mat2 bend = mat2(vec2(c, s), vec2(-s, c));
		VERTEX.yz = bend * (VERTEX.yz - own_knee.xy) + own_knee.xy;
		NORMAL.yz = bend * NORMAL.yz;
	}
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	if (legs > 0.) {
		// They hop: down into the leg, up and forward.
		seed = fract(NODE_POSITION_WORLD.x * .37 + NODE_POSITION_WORLD.z * .53 + own_gait.z);
		float beat = TIME * tempo + seed * 6.283;
		float hop = max(0., sin(beat)) * own_gait.x;
		float high = clamp(VERTEX.y / 1.2, 0., 1.);
		float swing = UV2.y >= 10.5 ? cos(beat + (UV2.y - 10.) * 1.4) : -cos(beat);
		VERTEX.z += swing * .20 * legs * (1. - high) * own_gait.x;
		VERTEX.y += hop * .16 * legs;
		VERTEX.z += high * high * (.10 * sin(beat + .8) * own_gait.x - .40 * own_act.x + .55 * own_act.y - .45 * own_act.z);
		float gone = max(0., own_act.w) + max(0., -own_act.w);
		VERTEX *= 1. - .98 * gone;
		float glance = .55 * sin(own_gait.y); // It looks where it goes, but the character stays readable.
		float c = cos(glance), s = sin(glance);
		VERTEX.xz = mat2(vec2(c, -s), vec2(s, c)) * VERTEX.xz;
		NORMAL.xz = mat2(vec2(c, -s), vec2(s, c)) * NORMAL.xz;
	}
}

// What the paint sees: the dark board, a warm evening on the horizon, two long soft boxes above on the left, upright
// strips of light on both sides, a cold strip behind. The plates are nearly flat, so each takes one tone and a gleam runs along its bevels.
vec3 studio(vec3 r, float soft) {
	vec3 sky = mix(vec3(.13, .20, .22), vec3(.02, .035, .05), smoothstep(.05, .9, r.y));
	vec3 ground = mix(vec3(.030, .040, .046), vec3(.060, .078, .084), smoothstep(-.8, -.05, r.y));
	vec3 seen = mix(ground, sky, smoothstep(-.02 - soft, .02 + soft, r.y));
	float far = r.y - .07;
	seen += vec3(1., .66, .38) * exp(-pow(far / ((far < 0. ? .035 : .16) + soft * .5), 2.)) * dusk;
	vec3 key = normalize(vec3(-.50, .72, .48));
	vec3 across = normalize(cross(key, vec3(0., 1., 0.)));
	vec3 rise = cross(across, key);
	float ahead = dot(r, key);
	vec2 at = vec2(dot(r, across), dot(r, rise)) / max(ahead, .05);
	float edge = .012 + soft;
	float box = smoothstep(.95 + edge, .95 - edge, abs(at.x)) * smoothstep(.075 + edge, .075 - edge, abs(abs(at.y) - .15)) * step(0., ahead);
	seen += vec3(1., .97, .90) * box * 1.7 / (1. + soft * 2.);
	float round_ = atan(r.x, r.z);
	float tall = smoothstep(-.10, .05, r.y) * smoothstep(.80, .55, r.y);
	seen += vec3(.80, .96, 1.) * tall * smoothstep(.10 + edge, .10 - edge * .5, abs(round_ - .95)) * 1.5 / (1. + soft * 4.);
	seen += vec3(1., .90, .76) * tall * smoothstep(.07 + edge, .07 - edge * .5, abs(round_ + 1.25)) * 1.5 / (1. + soft * 4.);
	vec3 rim = normalize(vec3(.35, .42, -.85));
	seen += vec3(.62, .92, 1.) * smoothstep(.80 - soft, .93 + soft * .3, dot(r, rim)) * 2.2;
	// A wide paper screen behind the camera, so that what looks at the player is never black.
	// Only the colour coat sees it: in the clear coat it would turn the red into pink.
	seen += vec3(.86, .92, .95) * smoothstep(.30, 1., dot(r, normalize(vec3(-.10, .30, .95)))) * 1.3 * step(.2, soft);
	return seen;
}

// A line of ink, thinner than a pixel it fades instead of breaking up.
float ink(float from, float half_width, float pixel) {
	return smoothstep(half_width + pixel, half_width, abs(from)) * clamp(half_width * 2.5 / pixel, 0., 1.);
}

// One field of the thunder pattern 回: a square spiral.
float thunder(vec2 at, float pixel) {
	vec2 p = (fract(at) - .5) * 2.;
	float way = max(abs(p.x), abs(p.y)) * 2.5 + atan(p.y, p.x) / 6.2832;
	return smoothstep(.50, .30, abs(fract(way) - .5) * 2.) * clamp(.10 / pixel, 0., 1.);
}

void fragment() {
	int paint = int(UV.x + .5);
	bool part = UV2.y >= 9.5;
	if ((only == 1 && part) || (only == 2 && !part)) discard;
	float open = mix(.18, 1., COLOR.r);
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, VIEW), 0., 1.);
	vec3 r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, n), 0.)).xyz;
	vec3 up = (INV_VIEW_MATRIX * vec4(n, 0.)).xyz;
	float fresnel = pow(1. - facing, 5.);
	vec3 pure = light_of(face), side = light_of(candy), glowing = light_of(light);
	vec3 base = vec3(.03);
	vec3 seen = vec3(0.);
	float metal = 0., rough = .4;
	if (paint == 0) {
		base = mix(side, pure, smoothstep(.20, .90, facing)) * .58;
		metal = .25; rough = .42;
		seen = studio(r, .012) * (.11 + .80 * fresnel) * coat + base * studio(r, .30) * .9;
	} else if (paint == 1) {
		base = light_of(cut); metal = .9; rough = .22;
		seen = base * studio(r, .10) * .75;
	} else if (paint == 8) {
		base = mix(light_of(flank), light_of(second), smoothstep(.20, .90, facing)) * .85;
		metal = .5; rough = .34;
		seen = studio(r, .012) * (.10 + .80 * fresnel) * coat + base * studio(r, .30) * .9;
	} else if (paint == 5) {
		base = light_of(flank) * mix(.55, 1., facing);
		metal = .35; rough = .38;
		seen = studio(r, .015) * (.09 + .80 * fresnel) * coat + base * studio(r, .4) * .7;
	} else if (paint == 7) {
		base = light_of(shell);
		metal = .35; rough = .35;
		seen = studio(r, .05) * (.05 + .8 * fresnel) * coat + base * studio(r, .4) * .4;
	} else if (paint == 2) {
		base = vec3(.060, .068, .074); metal = .8; rough = .42;
		seen = vec3(.30, .33, .35) * min(studio(r, .35), vec3(.9)) * .45;
	} else if (paint == 3) {
		base = vec3(.018); rough = .75;
		float tread = smoothstep(.40, .55, abs(fract(UV.y * 44. + abs(fract(UV2.x * 2.) - .5) * 2.) - .5) * 2.);
		base *= mix(.35, 1.5, tread);
		seen = studio(r, .5) * (.012 + .08 * fresnel) * mix(.3, 1., tread);
	}
	float lit = 0.;
	// All that is drawn on the plates, without geometry: hairlines, a cuff of thunder pattern, the second tone.
	float speck = texture(grain, vec2(UV.y * 1.7, UV2.x * 2.6 + UV.x * .3)).r;
	if (paint == 0 || paint == 8 || paint == 5) {
		float worn = wear * smoothstep(.52, .72, speck);
		vec2 size = COLOR.gb * vec2(8., 1.);
		if (paint == 0 && (!part || UV2.y > 19.5) && size.y > .01) {	// Plates, and blades from 20 on.
			float s = (UV2.x - .5) * 4.;
			vec2 at = vec2(UV.y * size.x, s * size.y);          // In metres on the plate.
			float rim = .62 * size.y - abs(at.y);                // From the edge of the face.
			float pixel = max(max(fwidth(at.x), fwidth(at.y)), .0005);
			// The fraction of the phase tells what a plate wears: 0 seam and second tone, .5 a cuff as well, .25 nothing.
			float kind = abs(fract(UV2.y + .125) - .125);
			float dressed = step(.05, abs(kind - .25));
			float seam_at = (UV.y - .70) * size.x - abs(at.y) * .55;
			float tone = dressed * smoothstep(-pixel, pixel, seam_at);
			vec3 other = mix(light_of(face), light_of(second), trim) * mix(.55, 1., smoothstep(.20, .90, facing)) * .58;
			base = mix(base, other, tone);
			seen = mix(seen, studio(r, .012) * (.11 + .80 * fresnel) * coat + other * studio(r, .30) * .9, tone);
			float cutting = dressed * ink(seam_at, .022, pixel);
			lit = dressed * ink(seam_at, .007, pixel);
			// A hairline of gold follows the edge, and closes in front of the seam.
			float gold = ink(rim - .055, .0065, pixel) * smoothstep(.05, .06, UV.y) * smoothstep(.97, .95, UV.y);
			gold = max(gold, dressed * ink(seam_at + .060, .0065, pixel) * step(.055, rim));
			if (abs(kind - .5) < .05) {
				const float CELL = .150;
				float cuff = (at.x - size.x * .24) / CELL;
				float inside = step(0., cuff) * step(cuff, 1.) * step(.065, rim);
				float columns = max(1., floor((.62 * size.y - .065) * 2. / CELL));
				float beside = (at.y / ((.62 * size.y - .065) * 2.) + .5) * columns;
				gold = max(gold, inside * thunder(vec2(beside, cuff), pixel / CELL));
				gold = max(gold, max(ink((cuff + .16) * CELL, .008, pixel), ink((cuff - 1.16) * CELL, .008, pixel)) * step(.055, rim));
			}
			if (abs(kind - .75) < .05) {	// The giant: panels, and four vents that show how large it is.
				float half_ = .62 * size.y;
				float across = at.x - size.x * .36 - (at.y > 0. ? .13 : 0.) ;
				float gap = ink(across, .011, pixel) * step(abs(at.y), half_ - .055);
				gap = max(gap, ink(at.y, .011, pixel) * step(0., across + .13) * step(across, .13));
				vec2 vent = vec2(at.x - size.x * .50, at.y + half_ * .50);
				float number = clamp(floor(vent.x / .085 + 2.), 0., 3.);
				float slot = vent.x - (number - 1.5) * .085 - vent.y * .5;
				float cut_ = smoothstep(.019 + pixel, .019, abs(slot)) * smoothstep(half_ * .26 + pixel, half_ * .26, abs(vent.y));
				lit = max(lit, .6 * cut_ * smoothstep(-.004, .016, slot));
				gap = max(gap, cut_);
				base *= 1. - .85 * gap;
				seen *= 1. - .88 * gap;
				gold *= 1. - gap;
			}
			// The fold in the middle is a narrow bevel of its own and catches the light.
			float fold = ink(at.y - .05 * size.y, .009, pixel) * smoothstep(.0, .03, UV.y) * smoothstep(1., .97, UV.y);
			seen += (pure * .55 + vec3(.05)) * fold * (.35 + studio(r, .12)) * step(.05, size.x);
			// The lacquer is rubbed through where the edge is sharpest.
			float rubbed = scuff * step(legs, 0.) * smoothstep(.026, .0, rim) * smoothstep(.50, .62, speck);
			gold = max(gold, rubbed);
			vec3 leaf = light_of(cut);
			base = mix(base, leaf * .7, gold);
			seen = mix(seen, leaf * studio(r, .12) * .85, gold);
			metal = mix(metal, .9, gold);
			base *= 1. - .85 * cutting;
			seen *= 1. - .85 * cutting;
			// Metal in the paint, only seen from near.
			vec2 flake = floor(at * 190.);
			float spark = fract(sin(dot(flake, vec2(12.99, 78.23))) * 43758.5);
			seen *= 1. + (spark - .5) * .55 * clamp(.004 / pixel, 0., 1.);
		}
		base = mix(base, base * .35 + vec3(.02), worn * .7);
		rough = mix(rough, .75, worn);
		seen *= 1. - .6 * worn;
	} else if (paint == 1) {
		// Bare bright metal on the gold edges.
		float bare = smoothstep(.58, .74, texture(grain, vec2(UV.y * 5., UV2.x * 9.)).r) * scuff * step(legs, 0.);
		base = mix(base, vec3(.80, .82, .80), bare * .8);
		seen = mix(seen, vec3(.9, .92, .90) * studio(r, .15) * .8, bare * .8);
	}
	if (paint == 0) seen += pure * fill * facing * facing;
	// A shoulder: a light in the lacquer keeps its colour and never turns into a white patch.
	seen /= 1. + .45 * max(seen.r, max(seen.g, seen.b));
	float ground = mix(.42, 1., smoothstep(0., reach, spot.y));
	ALBEDO = shown(base * mix(.22, 1., COLOR.r) * ground);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = paint == 0 || paint == 8 ? .22 : .5;
	AO = COLOR.r;
	vec3 shine = seen * open * open * ground + glowing * lit * seam * power * (.8 + 1.5 * strike) * heat;
	if (paint == 4 || paint == 6) {
		// The light is hottest in the middle and moves slowly along the stroke. A strike sends a wave through it.
		float run = .82 + .18 * sin(TIME * 2.4 - UV.y * 9.) + 3. * strike * exp(-pow((UV.y - 1.3 + strike * 1.6) * 4., 2.));
		if (paint == 6 && part) {	// The core burns.
			vec3 q = spot * 1.1;
			float flame = texture(grain, q.xy + vec2(q.z, -TIME * .22)).r * .6 + texture(grain, q.xy * 2.3 + vec2(-q.z, -TIME * .45)).r * .5;
			run *= mix(.16, 1.25, smoothstep(.38, .72, flame));
		}
		vec3 fire = paint == 6 ? mix(glowing, light_of(heart), pow(facing, 3.)) * 1.5 : glowing;
		ALBEDO = vec3(0.);
		METALLIC = 0.;
		shine = fire * power * heat * run * (1. + 1.5 * strike + act.x + act.y);
	}
	EMISSION = shown(shine + (flash + max(0., act.z)) * (pure * .5 + .15));
}
