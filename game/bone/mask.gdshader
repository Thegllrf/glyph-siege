shader_type spatial;
// The face of 雨. Everything on the porcelain is drawn here from a few curves, so that her make-up can run.
// UV is the place on the mask in metres, its middle at .5; the eyes are at (+-.125, .035).
#include "res://scene/renderer.gdshaderinc"
uniform float ruin = 0.;	// 0 perfect, 1 one eye runs, 2 both, lipstick on the cheek and a crack, 3 the mask breaks.
uniform float blink = 0.;
uniform float flash = 0.;
uniform float heat = 1.;
uniform float gilt = 0.;	// 1: the mask is gold, the eyes are slits of fire.
uniform vec3 porcelain : source_color = vec3(.93, .95, 1.);
uniform vec3 rouge : source_color = vec3(.93, .10, .30);
uniform vec3 blue : source_color = vec3(.05, .22, .80);
uniform vec3 soot : source_color = vec3(.02, .03, .09);
uniform vec3 iris : source_color = vec3(.12, .78, 1.);
uniform vec3 rage : source_color = vec3(1., .12, .30);

float hash(float n) { return fract(sin(n * 91.7) * 4375.85); }

float noise(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0., 1., fract(p));
	float n = i.x + i.y * 57.;
	return mix(mix(hash(n), hash(n + 1.), f.x), mix(hash(n + 57.), hash(n + 58.), f.x), f.y);
}

float line(vec2 p, vec2 a, vec2 b) {
	vec2 q = p - a, d = b - a;
	return length(q - d * clamp(dot(q, d) / dot(d, d), 0., 1.));
}

// A drop of paint on its way down: a thin trail with a bead at its end.
float trail(vec2 p, float x, float top, float long_, float wide, float seed) {
	float t = (top - p.y) / max(long_, .001);
	float dx = p.x - x - .035 * sin(p.y * 7. + seed * 5.) * clamp(t, 0., 1.);
	float w = wide * mix(1., .50, clamp(t, 0., 1.)) * (.85 + .3 * noise(vec2(seed * 9., p.y * 9.)));
	float body = smoothstep(w, w * .55, abs(dx)) * smoothstep(1., .97, t) * step(0., t);
	float bead = smoothstep(wide, wide * .6, length(vec2(dx, (p.y - top + long_) * .75)));
	return max(body, bead * step(.04, long_));
}

void fragment() {
	vec2 p = (UV - .5) / .3;
	float pixel = max(fwidth(p.x), fwidth(p.y)) + .002;
	float e = p.x < 0. ? -1. : 1.;
	vec2 q = vec2(p.x * e, p.y);
	float own = clamp(e > 0. ? ruin : ruin - 1., 0., 1.);		// How far this eye has run.
	float angry = smoothstep(1., 2.6, ruin), wild = smoothstep(2.2, 3., ruin);

	vec3 c = porcelain, glow = vec3(0.);
	float rough = .20;
	c = mix(c, rouge, .34 * exp(-dot((q - vec2(.56, -.30)) * vec2(2.8, 3.6), (q - vec2(.56, -.30)) * vec2(2.8, 3.6))));

	// The eye, in its own slanted frame.
	float slant = mix(.27, .50, angry), l = .31;
	vec2 d = q - vec2(.43, .10 - .02 * angry);
	vec2 s = vec2(d.x * cos(slant) + d.y * sin(slant), -d.x * sin(slant) + d.y * cos(slant));
	float k = clamp(s.x / l, -1., 1.);
	float arch = (1. - k * k) * (1. - .18 * k);
	float high = arch * mix(.100, .115, angry) * (1. - .93 * blink) + .05 * wild * arch;
	float low_ = -arch * mix(.075, .085, angry);

	// Paint of the opera: rouge around the eye, up to the temple, with a blue heart at the lid.
	vec2 v = (s - vec2(.13, .10)) / vec2(.60, .25 + .10 * smoothstep(-.1, .5, s.x));
	float veil = smoothstep(1.05, .25, length(v)) * smoothstep(-.30, -.08, s.y + .05);
	veil *= 1. - .35 * own * noise(p * 14.);
	c = mix(c, rouge, .92 * veil);
	c = mix(c, blue, .95 * smoothstep(.15 + pixel, .0, s.y - high) * smoothstep(-.35, .10, s.x) * smoothstep(.62, .40, s.x) * step(0., s.y - high));

	// It runs: soot, blue and rouge, each trail at its own speed.
	float reach = own * (1. + .35 * wild);
	float run_soot = 0., run_blue = 0., run_rouge = 0.;
	run_rouge = max(trail(q, .60, .06, .62 * reach, .085, 2. + e), trail(q, .30, .02, .44 * reach, .070, 7. + e));
	run_blue = max(trail(q, .50, .04, .86 * reach, .050, 4. + e), trail(q, .20, .0, .60 * reach, .040, 9. - e));
	run_soot = max(trail(q, .40, .02, 1.06 * reach, .044, 1. + e), max(trail(q, .68, .12, .56 * reach, .034, 5. + e), trail(q, .27, .0, .78 * reach, .030, 3. - e)));
	c = mix(c, rouge, .75 * run_rouge);
	c = mix(c, blue, .85 * run_blue);
	c = mix(c, soot, .92 * run_soot);

	// Lips, a small bow. Later a hand has been across them.
	vec2 m = p - vec2(0., -.72 + .02 * angry);
	m.y -= (1. - angry) * .75 * m.x * m.x - .02;	// The hint of a smile.
	float wide = mix(.20, .26, angry), r = clamp(abs(m.x) / wide, 0., 1.);
	float bow = (.085 - .030 * smoothstep(.16, .0, r * .5)) * (1. - pow(r, 1.7)), under = -.095 * (1. - r * r);
	float lips = smoothstep(pixel, -pixel, max(m.y - bow, under - m.y)) * step(abs(m.x), wide);
	float swipe = smoothstep(1.2, 1.9, ruin);
	vec2 w = p - vec2(.0, -.72);
	float along = w.x / .62, off = w.y - .30 * along * along;
	float smear = step(0., along) * smoothstep(1., .5, along / max(swipe, .01)) * smoothstep(.12, .05, abs(off)) * smoothstep(.28, .62, noise(vec2(w.x * 3., off * 46.)) + .28 * (1. - along));
	c = mix(c, rouge, .80 * smear);
	c = mix(c, rouge * .85, lips);
	c = mix(c, soot, .85 * lips * smoothstep(.014 + pixel, .008, abs(m.y + .004 + .02 * r * r)));

	// A brow like a leaf of willow; it falls into a scowl.
	float bx = (q.x - .13) / .66;
	float brow_at = mix(.40 + .17 * sin(clamp(bx, 0., 1.) * 2.5), .22 + .50 * bx, angry);
	float brow = smoothstep(pixel, -pixel, abs(q.y - brow_at) - mix(.030, .050, angry) * sin(clamp(bx, 0., 1.) * 2.9 + .15)) * step(0., bx) * step(bx, 1.);
	c = mix(c, soot, brow * (1. - .5 * own * noise(p * 11.)));

	// The flower on her forehead: a drop between two petals.
	vec2 f = vec2(q.x, p.y - .62);
	float drop = smoothstep(pixel, -pixel, length(vec2(f.x, f.y + .02)) - .055 * (1. - smoothstep(-.02, .16, f.y)) );
	float petal = smoothstep(pixel, -pixel, length((f - vec2(.085, .035)) * mat2(vec2(.8, -.6), vec2(.6, .8)) / vec2(.75, 1.7)) - .055);
	c = mix(c, rouge, petal * (1. - angry));
	c = mix(c, iris, drop);
	glow += light_of(iris) * drop * 1.2;

	// The eye itself: white, a lens that glows, a long line of ink with a wing.
	float inside = smoothstep(pixel, -pixel, max(s.y - high, low_ - s.y)) * step(abs(s.x), l);
	vec3 burning = mix(light_of(iris), light_of(rage), wild);
	float ring = length(vec2(s.x + .02, (s.y - .026) * .95));
	float lens = smoothstep(.118 + pixel, .118 - pixel, ring);
	float pupil = smoothstep(pixel, -pixel, length(vec2((s.x + .02) * mix(1.4, 2.8, angry), s.y - .022)) - .052);
	c = mix(c, mix(vec3(.74, .84, .97), vec3(.05, .01, .03), max(wild, gilt)), inside);
	c = mix(c, vec3(.0, .03, .10), inside * lens);
	glow += burning * inside * (lens * (1. - pupil) * (1.5 - 1.1 * smoothstep(.070, .110, ring)) * (1. - gilt) + .5 * wild + 1.9 * gilt * mix(.35, 1., smoothstep(.0, .06, high - s.y)));
	glow += vec3(1.) * inside * smoothstep(.028 + pixel, .020, length(s - vec2(-.060, .060))) * (1. - wild) * (1. - gilt);
	float tail = clamp((s.x - l) / .30, 0., 1.);
	float lid = s.x > l ? .20 * tail * tail : high;
	float thick = s.x > l ? .036 * (1. - tail) : mix(.016, .040, smoothstep(-l, l, s.x));
	float ink = smoothstep(pixel, -pixel, abs(s.y - lid - thick * .4) - thick) * step(-l - .03, s.x) * step(s.x, l + .30);
	ink = max(ink, .8 * smoothstep(pixel, -pixel, abs(s.y - low_) - .010) * step(abs(s.x), l));
	c = mix(c, soot, ink);

	// Cracks, then the porcelain around one eye is gone: steel, and a bare lens in it.
	float crack = 9., broken = smoothstep(1.3, 2., ruin);
	crack = min(crack, line(p, vec2(-.30, 1.3), vec2(-.18, .92)));
	crack = min(crack, line(p, vec2(-.18, .92), mix(vec2(-.18, .92), vec2(-.34, .66), broken)));
	crack = min(crack, line(p, vec2(-.34, .66), mix(vec2(-.34, .66), vec2(-.10, .36), broken)));
	crack = min(crack, line(p, vec2(-.34, .66), mix(vec2(-.34, .66), vec2(-.66, .52), broken)));
	crack = min(crack, mix(9., line(p, vec2(.36, -.42), vec2(.22, -.80)), wild));
	crack = min(crack, mix(9., line(p, vec2(.36, -.42), vec2(.80, -.55)), wild));
	c = mix(c, vec3(.01, .015, .04), broken * smoothstep(.016 + pixel, .008, crack));
	vec2 h = p - vec2(-.52, .10);
	float edge = length(h * vec2(1., .86)) - (.37 + .13 * noise(vec2(atan(h.y, h.x) * 2.6 + 9., 3.)) + .05 * noise(h * 13.)) * smoothstep(2.1, 2.7, ruin);
	float hole = smoothstep(pixel, -pixel, edge) * step(2.1, ruin);
	float bare = smoothstep(pixel, -pixel, abs(edge) - .018) * step(2.1, ruin);
	float socket = length(p - vec2(-.44, .10));
	c = mix(c, vec3(.010, .011, .016) * (1. + .5 * step(.5, fract(p.y * 9.))), hole);
	glow *= 1. - hole;
	c = mix(c, vec3(.30, .34, .42), max(bare, hole * smoothstep(.022 + pixel, .016, abs(socket - .18))));
	glow += hole * light_of(rage) * smoothstep(.12 + pixel, .12 - pixel, socket) * (1.6 + 2.4 * smoothstep(.10, .0, socket));
	rough = mix(rough, .5, max(hole, max(run_soot, veil) * .6));

	// Soft light from the front, or the white would turn grey at night.
	float facing = clamp(dot(normalize(NORMAL), VIEW), 0., 1.);
	vec3 base = light_of(c);
	ALBEDO = shown(base * .62);
	ROUGHNESS = rough;
	SPECULAR = mix(.55, .08, hole);
	METALLIC = gilt * .75;
	EMISSION = shown(base * (.10 + .24 * facing) + glow * heat * 1.5 + flash * (base * .5 + .1));
}
