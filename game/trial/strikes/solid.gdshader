shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
// The solid bodies of the great blows: swords that fall, thorns that shoot up, rocks that rise and crash, their chips, what
// the mech throws and what it carries. One instance is one body, its transform holds the twelve numbers of fx/stage.gd: the
// vertex stage does all the motion. Lit here, because a hundred of them must not cost a light pass.
#include "res://scene/renderer.gdshaderinc"

uniform float now;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable; // Its blue is cracks.
uniform vec3 mech;       // CARRIED: where the mech stands, how large the change to its new look is, since when the last blow.
uniform float pop = 1.0;
uniform float cast = 9.0;
varying flat vec2 heat;  // How much it glows, and how much of it is left.
varying flat int tint;   // 0 to 4: 金 木 水 火 土.
varying flat int kind;
varying vec3 norm;
varying vec3 spot;
varying vec3 own;        // In the body.

const int SWORD = 0;
const int THORN = 1;
const int ROCK = 2;
const int CHIP = 3;
const int FLIGHT = 4;
const int CARRIED = 5;
const int SLAB = 6;

const float FALL = 0.15;  // Seconds of a sword from the sky.
const float SKY = 15.0;
const float SHOOT = 0.12; // Of a thorn.
const float CRASH = 0.36; // A rock is down again.
const float GRAVITY = 24.0;

const vec3 DARK[5] = { vec3(.13, .055, .010), vec3(.008, .026, .008), vec3(.010, .045, .16), vec3(.12, .018, .006), vec3(.012, .008, .006) };
const vec3 BODY[5] = { vec3(.72, .40, .055), vec3(.035, .125, .020), vec3(.05, .30, .80), vec3(.75, .20, .02), vec3(.072, .043, .023) };
const vec3 PALE[5] = { vec3(1.25, 1.0, .52), vec3(.55, .95, .22), vec3(.75, 1.05, 1.25), vec3(1.3, .85, .30), vec3(.95, .74, .44) };
const vec3 GLOW[5] = { vec3(1.5, 1.0, .30), vec3(.30, 1.15, .10), vec3(.25, .85, 1.5), vec3(1.5, .62, .10), vec3(1.45, .72, .14) };
const vec3 KEY = vec3(-.5003, .7205, .4803); // The long box of light in bone/lacquer.gdshaderinc.

mat3 stand(vec3 up, float turn) {
	vec3 ahead = vec3(sin(turn), 0.0, cos(turn));
	ahead = abs(dot(ahead, up)) > .95 ? vec3(ahead.z, 0.0, -ahead.x) : ahead;
	vec3 side = normalize(cross(up, ahead));
	return mat3(side, up, cross(side, up));
}

mat3 tumble(float a, float seed) {
	vec3 k = normalize(vec3(sin(seed * 37.0), .4, cos(seed * 37.0)));
	float s = sin(a), c = cos(a), d = 1.0 - c;
	return mat3(vec3(c + d * k.x * k.x, d * k.x * k.y + s * k.z, d * k.x * k.z - s * k.y),
		vec3(d * k.x * k.y - s * k.z, c + d * k.y * k.y, d * k.y * k.z + s * k.x),
		vec3(d * k.x * k.z + s * k.y, d * k.y * k.z - s * k.x, c + d * k.z * k.z));
}

float back(float x) { // Out beyond the goal and home.
	x = clamp(x, 0.0, 1.0) - 1.0;
	return 1.0 + x * x * (2.9 * x + 1.9);
}

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // size, birth, life + 8 for each element
	vec3 look = MODEL_MATRIX[1].xyz; // kind, power, seed
	vec3 aim = MODEL_MATRIX[2].xyz;
	vec3 at = MODEL_MATRIX[3].xyz;
	int element = int(form.z / 8.0);
	float life = form.z - 8.0 * float(element);
	float age = now - form.y;
	float left = life - age;
	float seed = look.z;
	float size = form.x;
	kind = int(look.x);
	tint = clamp(element - 1, 0, 4);
	own = VERTEX;
	mat3 turn = mat3(1.0);
	vec3 body = VERTEX * size;
	heat = vec2(0.0, 1.0);
	bool there = age >= 0.0 && left > 0.0;
	if (kind == SWORD) {
		float x = min(age / FALL, 1.0);
		float after = max(age - FALL, 0.0);
		float gone = 1.0 - smoothstep(0.0, .22, left);
		vec3 up = normalize(aim + vec3(cos(seed * 40.0), 0.0, sin(seed * 40.0)) * .13 * exp(-9.0 * after) * sin(62.0 * after));
		turn = stand(up, seed * 6.0);
		at += up * (SKY * (1.0 - x * x) - .14 * size + 5.0 * gone * gone);
		body.xz *= 1.0 - gone * .9;
		heat.x = max(x < 1.0 ? 1.0 : exp(-7.0 * after), gone * 1.6);
	} else if (kind == THORN) {
		float gone = 1.0 - smoothstep(0.0, .28, left);
		float tall = look.y * back(age / SHOOT);
		tall *= mix(1.0, .72, smoothstep(.45, .80, age)) * (1.0 - gone); // Out of the way of what stands behind.
		float thick = size * (1.0 - .6 * gone);
		body = VERTEX * vec3(thick, tall, thick);
		vec3 lean = mix(vec3(aim.x * -.6, aim.y, aim.z * -.6), aim, smoothstep(.06, .24, age)); // It closes like a hand.
		vec3 up = normalize(lean + vec3(sin(seed * 50.0), 0.0, cos(seed * 50.0)) * .06 * sin(age * 9.0 + seed * 9.0));
		turn = stand(up, seed * 6.28);
		at.y -= .06 + .11 * size; // The foot is cut off flat.
		heat.x = exp(-9.0 * age);
	} else if (kind == ROCK) {
		float up = 1.0 - pow(1.0 - clamp(age / .20, 0.0, 1.0), 2.6);
		float down = clamp((age - .25) / (CRASH - .25), 0.0, 1.0);
		at += aim * smoothstep(.10, CRASH, age);
		at.y += mix(mix(-size * .7, look.y, up), size * .20, down * down) - size * 1.1 * smoothstep(.0, .35, -left + .35);
		turn = tumble(seed * 6.0 + 3.6 * min(age, CRASH), seed);
		body *= vec3(1.15, .80, 1.0);
		heat.x = .9 * exp(-5.0 * age) + .7 * step(CRASH, age) * exp(-6.0 * (age - CRASH));
	} else if (kind == SLAB) {
		// aim: which way it tilts, and how far. It is torn out of the board, hangs, is slammed back and stays broken.
		float up = 1.0 - pow(1.0 - clamp(age / .21, 0.0, 1.0), 2.4);
		float down = clamp((age - .27) / (CRASH - .27), 0.0, 1.0);
		float high = up * (1.0 - down * down) + .10 * max(sin((age - CRASH) * 22.0), 0.0) * exp(-9.0 * max(age - CRASH, 0.0)) * step(CRASH, age);
		float lean = length(aim) * high + .05 * step(CRASH, age);
		vec3 k = normalize(cross(vec3(0.0, 1.0, 0.0), aim + vec3(.001, 0.0, 0.0)));
		float s = sin(lean), c = cos(lean), a = floor(seed * 4.0) * 1.5708;
		body = vec3(cos(a) * body.x - sin(a) * body.z, body.y, sin(a) * body.x + cos(a) * body.z);
		turn = mat3(vec3(c + k.x * k.x * (1.0 - c), s * k.z, k.x * k.z * (1.0 - c)), vec3(-s * k.z, c, s * k.x), vec3(k.x * k.z * (1.0 - c), -s * k.x, c + k.z * k.z * (1.0 - c)));
		at.y += look.y * high + mix(.02, .10, fract(seed * 13.0)) * smoothstep(0.0, .1, age) - .4 * (1.0 - smoothstep(0.0, .30, left));
		heat.x = .5 * up * (1.0 - down) + step(CRASH, age) * exp(-5.0 * (age - CRASH));
	} else if (kind == CHIP) {
		float land = (aim.y + sqrt(aim.y * aim.y + 2.0 * GRAVITY * max(at.y, 0.0))) / GRAVITY;
		float t = min(age, land);
		at += aim * t - vec3(0.0, .5 * GRAVITY * t * t, 0.0);
		at.y -= size * (1.0 - smoothstep(0.0, .25, left));
		turn = tumble(seed * 6.0 + 11.0 * t, seed);
		heat.x = exp(-4.0 * age) * look.y;
	} else if (kind == FLIGHT) {
		float x = clamp(age / life, 0.0, 1.0);
		vec3 way = normalize(aim);
		vec3 bow = vec3(0.0, look.y * 4.0 * x * (1.0 - x), 0.0);
		vec3 run = normalize(aim + vec3(0.0, look.y * 4.0 * (1.0 - 2.0 * x), 0.0));
		at += aim * x + bow;
		if (seed < 2.0) { // It flies on its point. From 2 on it rolls through the air.
			turn = stand(-run, 1.57);
			body -= vec3(0.0, size * .5, 0.0);
		} else {
			turn = tumble(seed * 6.0 + age * 16.0, seed);
		}
		heat.x = .55 + .3 * way.x * 0.0;
	} else {
		// aim: distance, height, angle. look.y: 0 a fan behind the mech, 1 a ring in the air, 2 a crown on the ground.
		float come = back(age / .34);
		float beat = exp(-3.5 * cast) * smoothstep(0.0, .05, cast);
		there = age >= 0.0;
		int way = int(look.y);
		body *= mix(.3, 1.0, clamp(come, 0.0, 1.2)) * pop;
		float far = aim.x * pop * mix(3.4, 1.0, come);
		if (way == 0) {
			float angle = aim.z + .035 * sin(now * 1.7 + aim.z * 3.0);
			vec3 out_ = normalize(vec3(cos(angle), sin(angle) * .94, -.34 * sin(angle) - .12));
			turn = stand(-out_, 0.0);
			at = mech + vec3(0.0, aim.y * pop, -.62) + out_ * (far + size * pop * (1.0 + .28 * beat));
		} else if (way == 1) {
			float angle = aim.z + now * 1.25;
			// High behind the mech, low in front of it: nothing may cover the character.
			at = mech + vec3(cos(angle) * far, (aim.y - 1.15 * sin(angle)) * pop + .13 * sin(now * 2.1 + aim.z * 5.0) + beat * .9, sin(angle) * far);
			turn = tumble(seed * 6.0 + now * .8, seed);
		} else {
			vec3 out_ = vec3(cos(aim.z), 0.0, sin(aim.z));
			at = mech + out_ * far;
			body.y *= aim.y * (1.0 + .5 * beat);
			turn = stand(normalize(out_ * (.62 + .05 * sin(now * 2.3 + aim.z * 4.0)) + vec3(0.0, 1.0, 0.0)), seed * 6.28);
		}
		heat.x = max(1.0 - age / .5, 0.0) * step(0.0, age) + beat * .8;
	}
	spot = turn * body + at;
	norm = turn * NORMAL;
	if (!there) {
		spot = vec3(0.0, -99.0, 0.0);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(spot, 1.0);
}

void fragment() {
	int paint = int(UV.x + .5);
	vec3 n = normalize(norm);
	vec3 v = normalize(CAMERA_POSITION_WORLD - spot);
	float lit = dot(n, KEY) * .5 + .5;
	float facing = clamp(dot(n, v), 0.0, 1.0);
	float gleam = dot(reflect(-v, n), KEY);
	bool stone = tint == 4;
	bool wood = tint == 1;
	vec3 low = DARK[tint];
	vec3 high = BODY[tint];
	if (tint == 0 && paint < 2) { // The blade itself is steel, gold is only what holds it.
		low = paint == 0 ? vec3(.030, .042, .060) : vec3(.16, .19, .22);
		high = paint == 0 ? vec3(.26, .32, .38) : vec3(.74, .80, .84);
	}
	vec3 c = mix(low, high, smoothstep(.22, .92, lit));
	c += PALE[tint] * smoothstep(stone ? .60 : .72, .92, gleam) * (stone ? .10 : (wood ? .30 : .55));
	c += vec3(.10, .20, .21) * pow(1.0 - facing, 3.0); // The cold evening behind it.
	if (stone && paint == 2) { // Still the board: green stone with a line of gold along the edge.
		float rough = texture(grain, own.xz * .45).r;
		c = mix(vec3(.016, .026, .022), vec3(.034, .056, .046), lit * (.4 + 1.1 * rough));
		float rim = max(abs(own.x), abs(own.z));
		c = mix(c, vec3(.62, .42, .13) * (.4 + .8 * lit), smoothstep(.415, .425, rim) * (1.0 - smoothstep(.445, .455, rim)));
		c += GLOW[4] * (1.0 - smoothstep(.02, .09, texture(grain, own.xz * .5 + .3).b)) * heat.x;
	} else if (stone) {
		vec3 q = own * 1.3;
		float rough = texture(grain, q.xy * .7 + q.z * .5).r;
		c *= .62 + .85 * rough;
		c = mix(c, c * 1.5 + PALE[4] * .05, smoothstep(.55, .95, n.y));
		c *= 1.0 - .35 * (1.0 - smoothstep(-.5, .3, own.y));
		float seam = 1.0 - smoothstep(.02, .10, texture(grain, q.xy * .55 + q.zx * .35).b);
		c += GLOW[4] * seam * (.22 + 1.5 * heat.x);
	} else if (wood) {
		float bark = texture(grain, vec2(own.x * 1.7 + own.z * 2.3, own.y * .45)).g;
		c = mix(vec3(.085, .040, .024) * (.30 + lit), c * .55, smoothstep(.42, .86, own.y + (bark - .5) * .45)); // Dark bark, green only towards the tip.
		c *= (paint == 1 ? 1.5 : .55) * (.55 + .9 * bark);
		c += (PALE[1] * .75 + GLOW[1] * .25) * smoothstep(.70, .96, own.y) * (paint == 1 ? 1.5 : 1.0);
	} else if (paint == 1 && tint > 0) {
		c = mix(c, PALE[tint] * (.25 + .75 * lit), .42);
	} else if (paint >= 2) {
		c = paint == 2 ? c * .9 + GLOW[tint] * .10 : c * vec3(.28, .22, .20);
	}
	if (!stone && !wood && paint < 2) { // A thin line of light down the middle of the blade.
		c += GLOW[tint] * (.55 + heat.x) * (1.0 - smoothstep(.006, .016, abs(own.x))) * step(.1, own.y);
	}
	c = mix(c, GLOW[tint] * (.65 + .5 * lit), clamp(heat.x, 0.0, 1.0) * (stone ? (paint == 2 ? .0 : .18) : (wood ? .42 * smoothstep(.2, .9, own.y) : .80)));
	ALBEDO = shown(c);
}
