// One paint shop for both armies: car lacquer with a clear coat over a steel bone, polished edges, light in the joints.
// The clear coat reflects a small studio that is written here, so it looks the same in every renderer and costs no texture.
// UV.x is the paint, UV.y the way along the stroke. UV2.y: below 10 a stroke, from 10 on a joint, a wheel, a blade.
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
uniform float seam = .8;        // How bright the lit seams across the plates are.
uniform float wear = 0.;        // Scratches and soot of an old machine.
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform float heat = 1.;
instance uniform vec4 own_act = vec4(0., 0., 0., 0.);
instance uniform vec3 own_gait = vec3(1., 0., 0.);
varying vec3 spot;
varying flat float seed;
varying flat vec4 act;

void vertex() {
	act = own_act;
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

// What the paint sees: the dark board, a bright line of mist on the horizon, a wide soft box above on the left,
// a cold strip behind, a warm lamp on the right.
vec3 studio(vec3 r, float soft) {
	vec3 sky = mix(vec3(.10, .17, .20), vec3(.02, .035, .05), smoothstep(.05, .9, r.y));
	vec3 ground = mix(vec3(.030, .040, .046), vec3(.075, .095, .10), smoothstep(-.8, -.05, r.y));
	vec3 seen = mix(ground, sky, smoothstep(-.03 - soft, .03 + soft, r.y));
	seen += vec3(.55, .72, .74) * exp(-pow((r.y - .05) / (.055 + soft * .5), 2.)) * .55;
	vec3 key = normalize(vec3(-.50, .72, .48));
	vec3 across = normalize(cross(key, vec3(0., 1., 0.)));
	vec3 rise = cross(across, key);
	float ahead = dot(r, key);
	vec2 at = vec2(dot(r, across), dot(r, rise)) / max(ahead, .05);
	float edge = .06 + soft;
	float box = smoothstep(.62 + edge, .62 - edge, abs(at.x)) * smoothstep(.30 + edge, .30 - edge, abs(at.y)) * step(0., ahead);
	seen += vec3(1., .97, .90) * box * 2.1 / (1. + soft * 3.);
	vec3 rim = normalize(vec3(.35, .42, -.85));
	seen += vec3(.62, .92, 1.) * smoothstep(.80 - soft, .93 + soft * .3, dot(r, rim)) * 2.2;
	vec3 warm = normalize(vec3(.92, .20, .34));
	seen += vec3(1., .62, .34) * smoothstep(.86 - soft, .98, dot(r, warm)) * .9;
	// A wide paper screen behind the camera, so that what looks at the player is never black.
	// Only the colour coat sees it: in the clear coat it would turn the red into pink.
	seen += vec3(.86, .92, .95) * smoothstep(.30, 1., dot(r, normalize(vec3(-.10, .30, .95)))) * 1.3 * step(.2, soft);
	return seen;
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
		base = mix(side, pure, smoothstep(.25, .95, facing)) * .50;
		metal = .45; rough = .36;
		seen = studio(r, .04) * (.13 + .85 * fresnel) * coat + base * studio(r, .30) * .9;
	} else if (paint == 1) {
		base = light_of(cut); metal = .9; rough = .22;
		seen = base * studio(r, .10) * .75;
	} else if (paint == 8) {
		base = mix(light_of(flank), light_of(second), smoothstep(.20, .90, facing)) * .85;
		metal = .5; rough = .34;
		seen = studio(r, .04) * (.12 + .85 * fresnel) * coat + base * studio(r, .30) * .9;
	} else if (paint == 5) {
		base = light_of(flank) * mix(.55, 1., facing);
		metal = .35; rough = .38;
		seen = studio(r, .05) * (.10 + .85 * fresnel) * coat + base * studio(r, .4) * .7;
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
	if (paint == 0) seen += pure * fill * facing * facing;
	float lit = 0.;
	// Seams across the plates and fine grain, both without geometry.
	if (paint == 0 || paint == 8 || paint == 5) {
		float across = UV2.x > .5 ? UV2.x - 1. : UV2.x;
		float along = UV.y + abs(across) * (paint == 0 ? 1.6 : .5);
		float wide = max(fwidth(along), .0001);
		float line = 0.;
		if (paint == 0) {
			// Two cuts with light between them, and on some plates three vents.
			// The fraction of the phase tells which: .5 vents, .25 a plain plate.
			float kind = abs(fract(UV2.y + .125) - .125);
			float cutting = step(.05, abs(kind - .25));
			line = cutting * smoothstep(1.4, .5, abs(along - .742) / max(wide, .030));
			lit = cutting * smoothstep(1.2, .4, abs(along - .742) / max(wide, .0075)) * clamp(.03 / wide, 0., 1.);
			if (abs(kind - .5) < .05) {
				float slot = abs(fract((along - .24) / .045) - .5) * 2.;
				line = max(line, smoothstep(.62, .50, slot) * step(.24, along) * step(along, .375) * step(abs(across), .034));
			}
		}
		line *= clamp(.05 / wide, 0., 1.);
		float speck = texture(grain, vec2(UV.y * 1.7, across * 9. + UV.x * .3)).r;
		float worn = wear * smoothstep(.52, .72, speck);
		base = mix(base, base * .35 + vec3(.02), worn * .7);
		rough = mix(rough, .75, worn);
		seen *= (1. - .75 * worn) * (1. - .85 * line);
		base *= 1. - .85 * line;
	}
	// A shoulder: a light in the lacquer keeps its colour and never turns into a white patch.
	seen /= 1. + .45 * max(seen.r, max(seen.g, seen.b));
	float ground = mix(.42, 1., smoothstep(0., reach, spot.y));
	ALBEDO = shown(base * mix(.30, 1., COLOR.r) * ground);
	METALLIC = metal;
	ROUGHNESS = rough;
	SPECULAR = .5;
	AO = COLOR.r;
	vec3 shine = seen * open * open * ground + glowing * lit * seam * power * (.8 + 1.5 * strike) * heat;
	if (paint == 4 || paint == 6) {
		// The light is hottest in the middle and moves slowly along the stroke. A strike sends a wave through it.
		float run = .82 + .18 * sin(TIME * 2.4 - UV.y * 9.) + 3. * strike * exp(-pow((UV.y - 1.3 + strike * 1.6) * 4., 2.));
		vec3 fire = paint == 6 ? mix(glowing, light_of(heart), pow(facing, 1.5)) * 1.7 : glowing;
		ALBEDO = vec3(0.);
		METALLIC = 0.;
		shine = fire * power * heat * run * (1. + 1.5 * strike + act.x + act.y);
	}
	EMISSION = shown(shine + (flash + max(0., act.z)) * (pure * .5 + .15));
}
