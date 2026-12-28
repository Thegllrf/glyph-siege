shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// What the great blows leave on the board, below all warnings: the character that each of them writes, embers, wet stone,
// roots, the seal of the swords, cracks, and the shadow of what comes from above.
#include "res://scene/renderer.gdshaderinc"

uniform float now;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D glyphs : filter_linear, repeat_disable; // glyphs.png, see tools/blows.py.
varying flat vec4 info; // kind, share of the life, seconds, seed
varying flat vec4 room; // half width, half length, power, element
varying vec2 face;

const int FIRE = 0;
const int WATER = 1;
const int WOOD = 2;
const int METAL = 3;
const int EARTH = 4;
const int SHADOW = 5;
const int SHOCK = 6;
const int WORD = 7;
const vec3 GOLD = vec3(1.30, .80, .20);
const vec3 FLAME = vec3(1.05, .42, .04);
const vec3 HEART = vec3(1.20, .80, .26);
const vec3 PALE = vec3(1.25, 1.10, .72);
const vec3 INK = vec3(.004, .008, .010);
const vec3 HUES[6] = { vec3(.95, 1.1, 1.0), vec3(1.30, .86, .20), vec3(.18, 1.10, .10), vec3(.10, .55, 1.35), vec3(1.35, .62, .10), vec3(1.15, .62, .18) };

const vec3 INKS[6] = { vec3(.7, .9, .8), vec3(.98, .60, .10), vec3(.10, .80, .06), vec3(.10, .55, 1.35), vec3(1.0, .34, .03), vec3(.95, .46, .10) };

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // half width, birth, life
	vec3 look = MODEL_MATRIX[1].xyz; // kind, power, seed
	vec3 aim = MODEL_MATRIX[2].xyz;  // half the length, along the lane
	int element = int(form.z / 8.0);
	float life = form.z - 8.0 * float(element);
	float age = now - form.y;
	float far = max(length(aim), .001);
	vec3 ahead = aim / far;
	info = vec4(look.x, age / life, age, look.z);
	room = vec4(form.x, far, look.y, float(element));
	vec3 at = MODEL_MATRIX[3].xyz;
	if (int(look.x) == SHADOW) {
		form.x *= mix(1.7, 1.0, clamp(age / life, 0.0, 1.0));
		far = form.x;
	}
	face = VERTEX.xy;
	vec3 side = cross(ahead, abs(ahead.y) > .5 ? normalize(CAMERA_POSITION_WORLD - at) : vec3(0.0, 1.0, 0.0)); // One that stands up looks at the camera.
	at += (side * VERTEX.x * form.x + ahead * VERTEX.y * far) * step(0.0, age) * step(age, life);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

vec4 over(vec4 top, vec4 below) {
	return top + below * (1.0 - top.a);
}

vec4 glow(vec3 light, float amount) {
	light *= max(amount, 0.0);
	return vec4(light, .45 * clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0));
}

vec3 cloud(vec2 p) { // p in metres.
	return texture(grain, p * .085 + info.w).rgb;
}

// How far inside the strokes of a character, in shares of half its height. p from -1 to 1, y up.
float written(vec2 p, int n) {
	vec2 cell = vec2(float(n % 4), float(n / 4));
	vec2 q = clamp(p, -1.16, 1.16);
	float d = texture(glyphs, (cell + .5 + vec2(q.x, -q.y) * .421875) / vec2(4.0, 2.0)).r;
	return (d * 255.0 - 128.0) / 127.0 * .296 - max(length(p - q), 0.0);
}

// 火: the character burns in the stone and cools, around it soot and sparks of ember.
vec4 fire(vec2 p, float age, float t) {
	vec2 m = p * room.x;
	float r = length(p);
	vec3 n = cloud(m);
	vec3 fine = cloud(m * 3.1 + vec2(0.0, -age * .7));
	float d = written(p / .86, 0) + (n.g - .5) * .10;
	float lit = smoothstep(-.02, .10, age * 6.0 - r);
	float cool = smoothstep(.45, 1.0, t);
	float body = smoothstep(-.015, .02, d) * lit;
	float core = smoothstep(.02, .11, d) * lit;
	float veins = smoothstep(.40, .75, fine.r + .25 * core - cool * .35);
	vec3 c = mix(FLAME, HEART, core * (1.0 - .8 * smoothstep(.1, .55, t))) * body * mix(1.0, .25 + veins, smoothstep(.15, .5, t)) * (1.0 - cool);
	c += FLAME * .40 * exp(-max(-d, 0.0) * 11.0) * (1.0 - body) * lit * (1.0 - smoothstep(.10, .70, t));
	float front = min(age * 11.0, 1.0);
	float coal = smoothstep(.62, .80, fine.g + .18 * n.r) * (1.0 - smoothstep(.55, 1.0, r)) * step(r, front) * (1.0 - smoothstep(.25, .85, t));
	c += FLAME * .85 * coal;
	c *= (1.0 - smoothstep(.78, 1.0, r));
	float soot = (1.0 - smoothstep(.45, 1.02, r + (n.r - .45) * .7)) * smoothstep(0.0, .08, age) * (1.0 - smoothstep(.55, 1.0, t));
	return over(glow(c, 1.0), vec4(INK, 1.0) * soot * .84);
}

// 水: a wet lane behind the wave, and foam that runs back.
vec4 water(vec2 p, float age, float t) {
	vec2 m = vec2(p.x * room.x, (p.y + 1.0) * room.y); // Metres from the start.
	float front = room.z * age - 1.6; // The crest is here.
	float wet = smoothstep(0.0, 1.2, front - m.y);
	float since = max(front - m.y, 0.0) / max(room.z, .1);
	vec3 n = cloud(m + vec2(0.0, -age * 1.1));
	vec3 fine = cloud(m * 2.3 + vec2(age * .5, age * -2.0));
	float side = abs(p.x) + (n.r - .45) * .22;
	float inside = (1.0 - smoothstep(.84, .96, side)) * wet;
	float dry = 1.0 - smoothstep(.45, 1.0, t);
	float shine = (1.0 - smoothstep(.0, .10, abs(fine.r - .47))) * .55 + (1.0 - smoothstep(.0, .06, abs(n.g - .5))) * .35;
	float rim = (1.0 - smoothstep(.0, .10, abs(side - .90))) * wet;
	vec3 c = vec3(.02, .16, .36) * .55 * inside + vec3(.25, .80, 1.25) * shine * .22 * inside + vec3(.75, 1.05, 1.2) * rim * .55;
	return over(glow(c, dry), vec4(vec3(.002, .02, .045), 1.0) * inside * dry * .72);
}

// 木: roots run out from the middle and draw the character.
vec4 wood(vec2 p, float age, float t) {
	vec2 m = p * room.x;
	float r = length(p);
	vec3 n = cloud(m);
	float d = written(p / .90, 2) + (n.r - .45) * .09;
	float grown = age * 5.5 - r + (n.r - .5) * .3;
	float lit = smoothstep(0.0, .12, grown);
	float gone = 1.0 - smoothstep(.72, 1.0, t);
	float young = exp(-7.0 * max(age - r * .18, 0.0));
	float body = smoothstep(-.02, .015, d) * lit;
	float edge = (1.0 - smoothstep(.0, .045, abs(d))) * lit;
	float a = atan(p.y, p.x) / 6.28318 * 13.0 + (n.r - .5) * 2.6 + n.g * .8;
	float root_ = smoothstep(.14 - .08 * r, .02, abs(fract(a) - .5)) * step(r, .97) * lit * smoothstep(.05, .2, r);
	vec3 c = vec3(.18, 1.05, .10) * (edge * (.50 + 1.2 * young) + body * (.06 + .9 * young) + root_ * (.16 + 1.1 * young));
	float dark = max(body * .85, max(root_ * .7, (1.0 - smoothstep(.55, 1.0, r)) * lit * .30));
	return over(glow(c, gone), vec4(vec3(.006, .022, .006), 1.0) * dark * gone);
}

// 金: a round seal that snaps shut around the character, on which the swords come down.
vec4 metal(vec2 p, float age, float t) {
	float r = length(p);
	float a = atan(p.y, p.x) / 6.28318;
	float close = 1.0 + .5 * (1.0 - smoothstep(0.0, .12, age));
	float q = r * close;
	float turn = a + age * .10;
	float line_ = (1.0 - smoothstep(.004, .014, abs(q - .965))) + .7 * (1.0 - smoothstep(.003, .009, abs(q - .915)));
	float marks = step(.5, fract(turn * 24.0)) * (1.0 - smoothstep(.012, .020, abs(q - .88)));
	float d = written(p * close / .80, 3);
	float gone = 1.0 - smoothstep(.55, 1.0, t);
	float flash = exp(-7.0 * max(age - .10, 0.0));
	vec3 n = cloud(p * room.x);
	float body = smoothstep(-.008, .010, d);
	float edge = (1.0 - smoothstep(.004, .030, abs(d)));
	vec3 c = GOLD * (line_ * .9 + marks * .5 + edge * .9) + mix(GOLD, PALE, .5) * body * (.22 + 1.0 * flash) + GOLD * .30 * exp(-max(-d, 0.0) * 14.0) * flash;
	c *= smoothstep(0.0, .05, age);
	c *= mix(1.0, smoothstep(.3, .6, n.g + .4 * gone), smoothstep(.4, .7, t));
	float dark = (1.0 - smoothstep(.94, 1.0, q)) * .50 + body * .3;
	return over(glow(c, gone), vec4(INK, 1.0) * dark * gone * smoothstep(0.0, .06, age));
}

// 土: the board breaks. Deep black cracks with a hot bottom, and the character pressed into the stone.
vec4 earth(vec2 p, float age, float t) {
	vec2 m = p * room.x;
	float r = length(p);
	vec3 n = cloud(m);
	float d = written(p / .72, 4) + (n.g - .5) * .035;
	float a = atan(p.y, p.x) / 6.28318;
	float open = smoothstep(0.0, .10, age);
	float reach = (.80 + .30 * (n.r - .5)) * open;
	float ray = abs(fract(a * 9.0 + (n.r - .5) * 1.5 + info.w) - .5) * r * 1.1;
	float net = texture(grain, m * .17 + info.w).b;
	float width_ = max(.050 * (1.0 - r / max(reach, .01)), 0.0);
	float crack = (1.0 - smoothstep(width_ * .35, width_, ray)) * step(.12, r) + (1.0 - smoothstep(.02, .075, net)) * step(r, reach) * (1.0 - smoothstep(.5, 1.0, r / max(reach, .01)));
	crack = clamp(crack, 0.0, 1.0);
	float body = smoothstep(-.010, .012, d) * open * room.z; // Without power there is no character.
	float rim = (1.0 - smoothstep(.008, .040, abs(d))) * open * room.z;
	float gone = 1.0 - smoothstep(.55, 1.0, t);
	float hot = exp(-3.2 * age);
	vec3 c = vec3(1.35, .66, .13) * (crack * (.30 + 1.2 * hot) + rim * (.45 + .9 * hot) + body * .8 * hot) + vec3(.9, .8, .6) * body * exp(-14.0 * age);
	float dust = (1.0 - smoothstep(.3, 1.0, r + (n.r - .5) * .5)) * .30;
	float dark = max(max(crack * .95, body * .80), dust);
	return over(glow(c, gone), vec4(vec3(.010, .006, .003), 1.0) * dark * gone);
}

// A character of foam or light alone. The power is its number in glyphs.png.
vec4 word(vec2 p, float age, float t) {
	vec3 n = cloud(p * room.x + vec2(0.0, -age * .8));
	vec3 fine = cloud(p * room.x * 2.6 + vec2(age * .9, -age * 1.4));
	float d = written(p / .86, int(room.z)) + (n.g - .5) * .030 + (fine.r - .45) * .022 + (int(room.w) == 5 ? .022 : .004); // The lying strokes are thin.
	float open = smoothstep(0.0, .10, age);
	float gone = smoothstep(.35, 1.0, t);
	float body = smoothstep(-.012, .012, d - gone * .055 + .010) * open;
	float lace = smoothstep(.40 + .5 * gone, .52 + .5 * gone, fine.g + .3 * n.r);
	int element = int(room.w);
	vec3 hue = element == 3 ? HUES[3] : INKS[element];
	float core = element == 3 ? lace : smoothstep(.004, .034, d) * (.65 + .35 * lace) * (1.0 - gone); // Colour at the edge, light in the middle.
	vec3 c = mix(hue * .75, element == 3 ? vec3(1.0, 1.15, 1.2) : hue * .55 + .42, core) * body * (1.0 - .6 * gone);
	c += hue * .35 * exp(-max(-d, 0.0) * 16.0) * open * (1.0 - body) * (1.0 - smoothstep(.82, 1.0, max(abs(p.x), abs(p.y))));
	return vec4(c * (1.0 - smoothstep(.7, 1.0, t)), body * .85 * (1.0 - smoothstep(.7, 1.0, t)));
}

vec4 shock(vec2 p, float t) {
	float r = length(p) + .0001;
	vec3 n = texture(grain, p / r * .35 + info.w).rgb;
	float behind = .96 * (1.0 - pow(1.0 - t, 3.0)) - r;
	float rough = n.r * .6 + n.g * .5;
	float edge = smoothstep(-.012, .004, behind) * (1.0 - smoothstep(.008, .03 + .16 * rough * rough, behind));
	float fade = 1.0 - smoothstep(.35, 1.0, t);
	float dust = smoothstep(0.0, .05, behind) * exp(-behind * 4.5) * rough;
	vec3 hue = HUES[int(room.w)];
	return over(glow(mix(hue, vec3(1.1), .25 * (1.0 - t)) * edge * room.z, fade), vec4(INK, 1.0) * dust * fade * .6);
}

void fragment() {
	int kind = int(info.x + .5);
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c;
	if (kind == FIRE) {
		c = fire(face, info.z, t);
	} else if (kind == WATER) {
		c = water(face, info.z, t);
	} else if (kind == WOOD) {
		c = wood(face, info.z, t);
	} else if (kind == METAL) {
		c = metal(face, info.z, t);
	} else if (kind == EARTH) {
		c = earth(face, info.z, t);
	} else if (kind == SHADOW) {
		float q = length(face);
		float rim = room.w < .5 ? 0.0 : (1.0 - smoothstep(.008, .040, abs(q - .94))) * t; // It closes in as the thing comes down.
		c = vec4(HUES[int(room.w)] * rim * .8, (1.0 - smoothstep(.62, 1.0, q)) * room.z * smoothstep(0.0, .4, t));
	} else if (kind == WORD) {
		c = word(face, info.z, t);
	} else {
		c = shock(face, t);
	}
	ALBEDO = added(c.rgb, 1.0);
	ALPHA = dimmed(clamp(c.a, 0.0, 1.0));
}
