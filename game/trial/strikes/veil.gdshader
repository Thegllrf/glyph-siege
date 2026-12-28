shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// What stands up in the great blows and lets light through: the wall of fire that rolls outwards, the breaking wave, single
// flames, the trail of what falls, dust and spray, and the fire and the water that the mech carries.
#include "res://scene/renderer.gdshaderinc"

uniform float now;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 mech;       // As in solid.gdshader.
uniform float pop = 1.0;
uniform float cast = 9.0;
varying flat vec4 info;  // kind, share of the life, seconds, seed
varying flat vec4 room;  // size, power, element, how hot
varying vec2 face;       // -1 to 1 across, 0 to 1 up
varying vec2 path;       // The same in metres.

const int WALL = 0;
const int WAVE = 1;
const int FLAME = 2;
const int BEAM = 3;
const int PUFF = 4;
const int COLUMN = 5;
const int TORCH = 6;
const int RIBBON = 7;
const float TURN = 6.2831853;

const vec3 PALE = vec3(1.20, .92, .38);
const vec3 GOLD = vec3(1.02, .47, .055);
const vec3 AMBER = vec3(.62, .145, .010);
const vec3 INK = vec3(.010, .007, .006);
const vec3 HUES[6] = { vec3(.95, 1.1, 1.0), vec3(1.30, .86, .20), vec3(.20, 1.10, .12), vec3(.10, .55, 1.35), vec3(1.35, .58, .08), vec3(1.10, .66, .24) };

// The wave from its back over the crest and the lip to the foot in front, ahead and up.
const vec2 BACK[9] = { vec2(-3.6, .0), vec2(-2.7, .35), vec2(-1.7, 1.15), vec2(-.75, 2.10), vec2(.25, 2.62), vec2(1.15, 2.35), vec2(1.45, 1.72), vec2(.72, 1.15), vec2(.55, .0) };

vec2 bent(float v) {
	float x = clamp(v, 0.0, .9999) * 8.0;
	int i = int(x);
	float f = x - float(i);
	vec2 a = BACK[max(i - 1, 0)], b = BACK[i], c = BACK[min(i + 1, 8)], d = BACK[min(i + 2, 8)];
	return .5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}

float back(float x) {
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
	float t = age / life;
	int kind = int(look.x);
	float size = form.x;
	bool there = age >= 0.0 && t <= 1.0;
	info = vec4(look.x, t, age, look.z);
	room = vec4(size, look.y, float(element), 0.0);
	face = vec2(VERTEX.x * 2.0, VERTEX.y);
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (kind == WALL) {
		float run = 1.0 - pow(1.0 - clamp(t / .80, 0.0, 1.0), 2.0);
		float r = mix(.5, size, run);
		float tall = look.y * smoothstep(0.0, .16, t) * (1.0 - smoothstep(.66, 1.0, t));
		float a = VERTEX.x * TURN;
		float y = VERTEX.y;
		float wave = sin(a * 5.0 + look.z * 9.0) * .16 + sin(a * 11.0 - age * 9.0) * .08;
		r += wave * .7 + y * y * (.75 + wave); // It leans outwards.
		at += vec3(cos(a) * r, y * tall * (1.0 + wave), sin(a) * r);
		path = vec2(a * size * .7, y * max(tall, .01));
	} else if (kind == WAVE) {
		float far = length(aim);
		vec3 ahead = aim / max(far, .001);
		vec3 side = cross(ahead, up);
		float gone = max(far - look.y * age, 0.0);
		float tall = smoothstep(0.0, .16, age) * smoothstep(0.0, 2.6, gone + .35);
		float x = VERTEX.x * 2.0;
		vec2 p = bent(VERTEX.y);
		float swell = sqrt(max(1.0 - pow(abs(x), 7.0), 0.0)) * (.92 + .09 * sin(x * 6.0 + age * 5.0 + look.z * 9.0) + .07 * sin(x * 15.0 - age * 7.0));
		float claw = smoothstep(.5, .68, VERTEX.y) * (1.0 - smoothstep(.70, .86, VERTEX.y)); // The lip reaches out in fingers.
		p += claw * vec2(.62, -.20) * (.5 + .5 * sin(x * 23.0 + look.z * 9.0)) * (.6 + .4 * sin(x * 9.0));
		at += ahead * (min(look.y * age, far) + p.x * mix(.6, 1.0, swell) - .9 * x * x) + side * x * size * (1.0 + .10 * p.y) + up * p.y * swell * tall * (size / 3.0) * 1.12;
		path = vec2(x * size, p.x);
		room.w = tall;
	} else if (kind == FLAME || kind == TORCH) {
		float grow;
		float tall = aim.y;
		if (kind == TORCH) {
			there = age >= 0.0;
			float beat = exp(-3.0 * cast) * smoothstep(0.0, .06, cast);
			grow = back(age / .4) * pop * (1.0 + .9 * beat);
			at = mech + at * pop;
			room.w = .8;
			t = .3;
		} else {
			grow = smoothstep(0.0, .14, t) * (1.0 - .55 * smoothstep(.45, 1.0, t));
			at += vec3(aim.x, 0.0, aim.z) * age;
			room.w = 1.0 - smoothstep(.1, .9, t);
		}
		vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - at));
		float lean = VERTEX.y * VERTEX.y * .22 * tall * sin(age * 7.0 + look.z * 20.0);
		at += side * (VERTEX.x * 2.0 * size * mix(.7, 1.0, grow) + lean) + up * VERTEX.y * tall * grow;
		at += (CAMERA_POSITION_WORLD - at) * .012;
		path = vec2(VERTEX.x * 2.0 * size, VERTEX.y * tall);
		info.y = t;
	} else if (kind == BEAM) {
		vec3 place = at + aim * VERTEX.y;
		vec3 side = normalize(cross(aim, CAMERA_POSITION_WORLD - place));
		at = place + side * VERTEX.x * 2.0 * size;
		path = vec2(VERTEX.x * 2.0 * size, VERTEX.y * length(aim));
	} else if (kind == PUFF) {
		float slow = (1.0 - exp(-3.2 * age)) / 3.2;
		at += aim * slow;
		float r = size * (.45 + .75 * (1.0 - pow(1.0 - clamp(t, 0.0, 1.0), 2.5)));
		vec4 view = VIEW_MATRIX * vec4(at, 1.0);
		vec2 q = vec2(VERTEX.x * 2.0, VERTEX.y * 2.0 - 1.0);
		view.xy += q * r;
		at = (INV_VIEW_MATRIX * view).xyz;
		face = q;
		path = q * r;
	} else if (kind == COLUMN) {
		float a = VERTEX.x * TURN;
		float r = size * mix(1.25, .92, smoothstep(0.0, .5, t)) * (1.0 + .25 * VERTEX.y * VERTEX.y);
		at += vec3(cos(a) * r, VERTEX.y * aim.y * smoothstep(0.0, .25, t), sin(a) * r);
		path = vec2(a * size, VERTEX.y * aim.y);
	} else { // RIBBON: a band of water on a leaning circle, that thins out behind its head.
		there = age >= 0.0;
		float beat = exp(-3.0 * cast) * smoothstep(0.0, .06, cast);
		float s = VERTEX.x + .5; // 0 the tail, 1 the head.
		float a = s * 4.6 + now * 3.1 + look.z;
		float r = size * pop * back(age / .5) * (1.0 + .45 * beat) * (1.0 + .10 * sin(a * 3.0 - now * 5.0));
		float thick = look.y * pop * sin(min(s * 1.25, 1.0) * 1.5708) * (1.0 - smoothstep(.93, 1.0, s)) * (1.0 + .5 * beat);
		vec3 out_ = vec3(cos(a), 0.0, sin(a));
		at = mech + out_ * r + up * (aim.y * pop + aim.x * r * sin(a + aim.z) + .10 * sin(a * 4.0 + now * 4.0));
		vec3 across = normalize(cross(vec3(-sin(a), 0.0, cos(a)), CAMERA_POSITION_WORLD - at));
		at += across * (VERTEX.y - .5) * thick;
		path = vec2(s * 4.6 * size, (VERTEX.y - .5) * thick);
		face = vec2(s, VERTEX.y * 2.0 - 1.0);
	}
	if (!there) {
		at = vec3(0.0, -99.0, 0.0);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

vec4 over(vec4 top, vec4 below) {
	return top + below * (1.0 - top.a);
}

vec4 glow(vec3 light, float amount) {
	light *= max(amount, 0.0);
	return vec4(light, .5 * clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0));
}

// Fire in flat tones with a dark edge, as if it was cut. `heat` 1 is the heart, 0 the edge.
vec4 burn(float heat, float young) {
	float body = smoothstep(0.0, .05, heat);
	vec3 c = mix(AMBER * .75, AMBER * 1.25, smoothstep(.10, .16, heat));
	c = mix(c, GOLD, smoothstep(.26, .34, heat));
	c = mix(c, PALE, smoothstep(.56 - .2 * young, .66 - .2 * young, heat));
	return vec4(c, .88) * body;
}

vec4 wall(float t, float age) {
	float a = face.x * .5 + .5; // Round once, so the picture has to repeat in whole numbers.
	float y = face.y;
	vec2 up = vec2(0.0, age * 1.15);
	float n = texture(grain, vec2(a * 2.0, y * .22) + up * .55 + info.w).r;
	float lick = texture(grain, vec2(a * 5.0 + n * .12, y * .34) + up).g;
	float high = .60 + .75 * (texture(grain, vec2(a * 3.0, age * .30 + info.w)).r - .3);
	float heat = (1.0 - y / high) * .95 + (lick - .50) * 1.35 + (n - .45) * .5 - .55 * smoothstep(.55, 1.0, t);
	heat *= (1.0 - smoothstep(.86, 1.0, y));
	vec4 c = burn(heat, 1.0 - t);
	c += vec4(GOLD * .55 * exp(-y * 9.0) * (1.0 - t), 0.0);
	return c * (1.0 - smoothstep(.80, 1.0, t));
}

vec4 flame(float t, float age, float hot) {
	vec2 p = face;
	float seed = info.w * 7.0;
	float n = texture(grain, vec2(p.x * .10 + seed, p.y * .30 - age * .85 + seed)).r;
	float lick = texture(grain, vec2(p.x * .22 - seed, p.y * .42 - age * 1.5)).g;
	p.x += (n - .45) * 1.7 * p.y;
	float w = (1.0 - pow(p.y, 1.5)) * (.42 + .58 * smoothstep(0.0, .22, p.y)) * .92 + .02;
	float heat = (1.0 - abs(p.x) / w) * .85 + (lick - .48) * 1.1 + .10 * hot - .30 * p.y - .75 * smoothstep(.45, 1.0, t);
	heat *= (1.0 - smoothstep(.9, 1.0, abs(face.x))) * smoothstep(.0, .06, face.y + .03);
	return burn(heat, hot);
}

vec4 wave(float age, float tall) {
	float v = face.y;
	float x = path.x;
	vec3 n = texture(grain, vec2(x * .07, v * .55 - age * .25 + info.w)).rgb;
	vec3 fine = texture(grain, vec2(x * .24 + n.r * .2, v * 1.3 - age * .8)).rgb;
	float edge = abs(face.x) + (n.g - .5) * .16;
	// The lines of the water run up its back and over the crest.
	float s = abs(fract(x * .95 + (n.r - .5) * 2.2 + .25 * sin(v * 9.0)) - .5) * 2.0;
	vec3 deep = mix(vec3(.008, .045, .15), vec3(.020, .17, .44), smoothstep(.05, .55, v));
	vec3 c = mix(deep, vec3(.05, .42, .82), smoothstep(.45, .62, v) * (1.0 - smoothstep(.80, 1.0, v)));
	c = mix(c, vec3(.32, .85, 1.15), smoothstep(.66 + .25 * n.g, .92, s) * smoothstep(.10, .45, v) * .85);
	// Foam: claws at the lip, a torn seam behind it, lace at the tail.
	float claws = .055 + .13 * smoothstep(.35, .75, texture(grain, vec2(x * .33, info.w + age * .15)).g) + .05 * fine.g;
	float foam = 1.0 - smoothstep(claws * .8, claws, abs(v - .67));
	foam = max(foam, smoothstep(.62, .70, fine.g + .30 * smoothstep(.34, .60, v) * (1.0 - smoothstep(.72, .84, v))));
	foam = max(foam, smoothstep(.60, .66, fine.r + .35 * (1.0 - smoothstep(.0, .22, v))) * step(v, .3));
	foam = max(foam, smoothstep(.80, .90, edge) * .9);
	c = mix(c, vec3(.92, 1.08, 1.14) * (.80 + .35 * fine.r), foam);
	float a = mix(.90, 1.0, foam) * (1.0 - smoothstep(.93, 1.0, edge)) * smoothstep(0.0, .10, v + .25 * (fine.r - .3)) * smoothstep(.0, .5, tall);
	return vec4(c, 1.0) * a;
}

vec4 beam(float t) {
	float x = abs(face.x);
	vec3 hue = HUES[int(room.z)];
	float light = (1.0 - smoothstep(.0, .9, t)) * smoothstep(0.0, .25, face.y) * (1.0 - smoothstep(.55, 1.0, face.y));
	return glow(hue * exp(-x * 4.0) + vec3(1.2) * exp(-x * x * 90.0), light * room.y);
}

vec4 puff(float t) {
	float r = length(face);
	vec2 q = face * .16 + info.w * 5.0;
	float n = texture(grain, q + t * .05).r * .65 + texture(grain, q * 2.7).g * .35;
	float body = smoothstep(.0, int(room.y) == 1 ? .10 : .22, 1.0 - r - (n - .24) * (.9 + 1.5 * t));
	float high = clamp(.5 + .5 * (face.y - face.x * .5) + (n - .45) * 1.2, 0.0, 1.0);
	int kind = int(room.y);
	vec3 low = kind == 0 ? vec3(.050, .038, .026) : (kind == 1 ? vec3(.05, .22, .42) : vec3(.010, .009, .010));
	vec3 top = kind == 0 ? vec3(.36, .27, .17) : (kind == 1 ? vec3(.85, 1.05, 1.15) : vec3(.10, .070, .050));
	float a = body * (1.0 - smoothstep(.35, 1.0, t)) * (kind == 1 ? .92 : .62);
	return vec4(mix(low, top, smoothstep(.35, .85, high)), 1.0) * a;
}

vec4 column(float t, float age) {
	float a = face.x * .5 + .5;
	float n = texture(grain, vec2(a * 6.0, face.y * .12 - age * .9)).r;
	float strands = smoothstep(.50, .72, n + .15 * (1.0 - face.y));
	vec3 hue = HUES[int(room.z)];
	float light = (1.0 - smoothstep(.35, 1.0, t)) * (1.0 - face.y) * smoothstep(0.0, .05, face.y);
	return glow(hue * (.10 + .75 * strands), light);
}

vec4 ribbon() {
	float y = face.y;
	float n = texture(grain, vec2(path.x * .10 - now * .55, y * .10 + info.w)).r;
	float fine = texture(grain, vec2(path.x * .30 - now * 1.4, y * .25)).g;
	float d = abs(y + (n - .45) * .8);
	float body = 1.0 - smoothstep(.72, .84, d);
	float foam = max(smoothstep(.56, .66, d + (fine - .5) * .5), smoothstep(.955, .97, face.x + .02 * fine));
	vec3 c = mix(vec3(.02, .15, .42), vec3(.08, .50, .95), smoothstep(-.5, .6, y));
	c = mix(c, vec3(.35, .90, 1.2), (1.0 - smoothstep(.03, .10, abs(fract(d * 1.6 + n * 1.5) - .5))) * .8);
	c = mix(c, vec3(.90, 1.08, 1.15), foam);
	return vec4(c, 1.0) * body * .92;
}

void fragment() {
	int kind = int(info.x + .5);
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c;
	if (kind == WALL) {
		c = wall(t, info.z);
	} else if (kind == WAVE) {
		c = wave(info.z, room.w);
	} else if (kind == FLAME || kind == TORCH) {
		c = flame(t, info.z, room.w);
		if (kind == TORCH) { // It burns all the time: gold, not white, and one sees the board through it.
			c = vec4(min(c.rgb, GOLD * c.a), c.a) * .72;
		}
	} else if (kind == BEAM) {
		c = beam(t);
	} else if (kind == PUFF) {
		c = puff(t);
	} else if (kind == COLUMN) {
		c = column(t, info.z);
	} else {
		c = ribbon();
	}
	ALBEDO = added(c.rgb, 1.0);
	ALPHA = dimmed(clamp(c.a, 0.0, 1.0));
}
