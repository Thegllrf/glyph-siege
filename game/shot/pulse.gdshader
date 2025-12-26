shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// Everything round: muzzle flashes, the shell, hits, the fireball and the marks of special hits.
// One instance is one quad that faces the camera, with +x along the shot on the screen.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
uniform vec3 mouth; // Where the muzzle is now.
varying flat vec4 info; // role, share of the life, power, seed
varying flat vec4 hue;
varying flat vec3 tint;
varying vec2 face;

const int MUZZLE_DART = 0;
const int MUZZLE_SHELL = 1;
const int SHELL = 2;
const int SLASH = 3;
const int STAR = 4;
const int BLOW = 5;
const int FIREBALL = 6;
const int CRITICAL = 7;
const int COUNTER = 8;

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // half size, birth, life
	hue = hue_of(form);
	vec3 look = MODEL_MATRIX[1].xyz; // role, power, seed. The shell: height of its bow, 1 + how much it hides halfway
	vec3 aim = MODEL_MATRIX[2].xyz; // direction of the shot, way of the shell or colour of the counter
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = (now - form.y) / form.z;
	int role = int(look.x);
	at += role <= MUZZLE_SHELL ? mouth : vec3(0.0);
	info = vec4(look.x, t, look.y, look.z);
	tint = aim;
	vec2 turn = vec2(1.0, 0.0);
	if (role == SHELL) {
		float x = clamp(t, 0.0, 1.0);
		at += aim * x + vec3(0.0, 4.0 * look.y * x * (1.0 - x), 0.0);
		aim.y += 4.0 * look.y * (1.0 - 2.0 * x);
		form.x *= 1.0 - step(0.5, look.z - 1.0) * step(0.2, x) * step(x, 0.92);
	}
	if (role < CRITICAL) {
		vec2 flat_aim = (VIEW_MATRIX * vec4(aim, 0.0)).xy;
		turn = length(flat_aim) > 0.001 ? normalize(flat_aim) : turn;
	}
	vec4 pos = VIEW_MATRIX * vec4(at, 1.0);
	// Hits lie in front of the body that they strike.
	pos.z += role >= SLASH ? 0.75 : 0.0;
	pos.xy += (turn * VERTEX.x + vec2(-turn.y, turn.x) * VERTEX.y) * form.x * step(0.0, t) * step(t, 1.0);
	POSITION = PROJECTION_MATRIX * pos;
	face = VERTEX.xy;
}

float ease(float t) {
	return 1.0 - pow(1.0 - clamp(t, 0.0, 1.0), 3.0);
}

// A cut that is thin at both ends, drawn from -x to +x.
vec4 cut(vec2 p, float t, float gold) {
	p.y += 0.20 * p.x * p.x - 0.07;
	float drawn = 1.0 - smoothstep(-0.15, 0.0, p.x - (-1.1 + 2.4 * ease(t * 3.2)));
	float thick = 0.105 * pow(max(0.0, 1.0 - p.x * p.x), 1.3) * (1.0 - 0.7 * t);
	float d = abs(p.y) / max(thick, 0.0005);
	float light = 1.0 - smoothstep(0.16, 0.62, t);
	vec3 c = PALE * 1.3 * exp(-d * d * 4.5) + JADE * 1.1 * exp(-d * 1.2) + GOLD * gold * line(d - 1.35, 0.5);
	float ink = (1.0 - smoothstep(0.8, 1.15, d)) * smoothstep(0.2, 0.5, t) * (1.0 - smoothstep(0.55, 1.0, t)) * 0.7;
	float inside = 1.0 - smoothstep(0.8, 1.0, abs(p.x));
	return over(glow(c, light * drawn * inside), vec4(INK * ink, ink) * drawn);
}

// Across the shot, leaning like the wave that made it. The empowered blade cuts twice.
vec4 slash(vec2 p, float t) {
	float lean = sign(info.w) * 1.15;
	vec2 q = vec2(cos(lean) * p.x + sin(lean) * p.y, cos(lean) * p.y - sin(lean) * p.x);
	vec4 c = cut(q, t, 0.0);
	if (info.z > 1.5) {
		vec2 r = vec2(cos(lean) * p.x - sin(lean) * p.y, cos(lean) * p.y + sin(lean) * p.x);
		c = over(cut(r, t - 0.10, 1.0) * step(0.10, t), c);
	}
	return c;
}

float rays(vec2 p, float thin) {
	return exp(-abs(p.y) * thin) * (1.0 - smoothstep(0.0, 1.0, abs(p.x)));
}

vec4 star(vec2 p, float t, vec3 body) {
	float r = length(p);
	float out_ = ease(t);
	float light = (rays(vec2(p.x * 0.95 - 0.10, p.y), 26.0 + 40.0 * t) + 0.6 * rays(p.yx * 1.7, 24.0 + 40.0 * t)) * (1.0 - smoothstep(0.1, 0.85, t));
	float ring = line(r - 0.16 - 0.42 * out_, 0.055 * (1.0 - t) + 0.012) * (1.0 - t) * smoothstep(-0.5, 0.6, noise(vec2(atan(p.y, p.x) * 3.0, info.w * 9.0)) - 0.15);
	float heart = exp(-r * r * 34.0) * (1.0 - smoothstep(0.0, 0.45, t));
	return glow(body * (light + ring * 0.9) + PALE * 1.4 * (heart + 0.55 * light * exp(-r * 4.0)), 1.0 - smoothstep(0.9, 1.0, r));
}

// One pointed ray from the centre.
float spike(vec2 p, float angle, float reach, float width) {
	vec2 q = vec2(cos(angle) * p.x + sin(angle) * p.y, cos(angle) * p.y - sin(angle) * p.x);
	float x = clamp(q.x / reach, 0.0, 1.0);
	float w = width * (1.0 - x) + 0.002;
	return exp(-q.y * q.y / (w * w)) * smoothstep(-0.04, 0.03, q.x) * (1.0 - smoothstep(0.7, 1.0, x));
}

vec4 muzzle_dart(vec2 p, float t) {
	float reach = 0.55 + 0.45 * ease(t * 3.0);
	float wide = 0.55 + 0.25 * info.w;
	float light = spike(p, 0.0, reach, 0.085) + 0.7 * spike(p, wide, reach * 0.55, 0.055) + 0.7 * spike(p, -wide, reach * 0.55, 0.055);
	float heart = exp(-dot(p, p) * 70.0);
	return glow(GOLD * (light + heart) + PALE * (light * light * 0.6 + heart * 0.8), 1.0 - smoothstep(0.35, 1.0, t));
}

// Fire that opens towards +x, with two jets from the muzzle brake.
vec4 muzzle_shell(vec2 p, float t) {
	float r = length(p) + 0.0001;
	vec2 way = p / r;
	float open = pow(max(0.0, way.x), 2.0);
	float lick = noise(way * 5.0 + vec2(info.w * 40.0 - t * 5.0, r * 3.0)) * 0.6 + noise(way * 13.0 + r * 5.0 - t * 8.0) * 0.4;
	float d = r / (0.16 + (0.35 + 0.75 * lick) * open * (0.5 + 0.7 * ease(t * 2.5)));
	float cool = d + t * 0.9;
	vec3 c = PALE * (1.0 - smoothstep(0.1, 0.5, cool)) + GOLD * (1.0 - smoothstep(0.3, 0.8, cool)) + EMBER * (1.0 - smoothstep(0.6, 1.0, d));
	c += JADE * 0.8 * line(d - 1.0, 0.10) * smoothstep(0.35, 0.7, lick);
	float jets = spike(p, 1.9, 0.62 * ease(t * 4.0), 0.075) + spike(p, -1.9, 0.62 * ease(t * 4.0), 0.075);
	c += (EMBER + GOLD * 0.6) * jets * (1.0 - smoothstep(0.2, 0.7, t));
	return glow(c, 1.0 - smoothstep(0.35, 1.0, t));
}

vec4 shell(vec2 p) {
	vec2 q = p - vec2(0.30, 0.0);
	float r = length(q);
	float lick = noise(vec2(p.x * 3.0 + info.y * 16.0, p.y * 8.0 + info.w * 9.0)) * 0.6 + noise(vec2(p.x * 8.0 + info.y * 30.0, p.y * 15.0)) * 0.4;
	float behind = clamp(-(q.x) / 1.2, 0.0, 1.0);
	float body = abs(p.y) / (0.30 * (1.0 - behind) + 0.02);
	float flame = (1.0 - smoothstep(0.35, 1.0, body + (lick - 0.45) * 1.3)) * step(q.x, 0.0) * (1.0 - behind);
	float ball = 1.0 - smoothstep(0.22, 0.31, r);
	vec3 c = EMBER * 1.1 * max(ball, flame) + GOLD * (exp(-r * r * 30.0) + 0.5 * flame * flame) + PALE * 1.2 * exp(-r * r * 95.0);
	// Jade on the bow only, like a bow wave.
	float bow = smoothstep(-0.15, 0.25, q.x / max(r, 0.001));
	c += (JADE * 1.5 + PALE * 0.25) * line(r - 0.36, 0.05) * bow + JADE * 0.45 * exp(-abs(r - 0.36) * 13.0) * bow;
	return glow(c, 1.0 - smoothstep(0.9, 1.0, length(p)));
}

// A tongue of fire torn off to the side by the pressure.
vec4 blow(vec2 p, float t) {
	float r = length(p) + 0.0001;
	vec2 way = p / r;
	float lick = noise(way * 4.0 + info.w * 50.0 + vec2(-t * 4.0, r * 2.0)) * 0.6 + noise(way * 11.0 - info.w * 20.0 + r * 4.0) * 0.4;
	float d = r / (0.10 + (0.25 + 0.55 * ease(t * 2.5)) * lick * (0.75 + 0.45 * way.x));
	float cool = d + t * 0.9;
	vec3 c = PALE * (1.0 - smoothstep(0.1, 0.55, cool)) + GOLD * (1.0 - smoothstep(0.3, 0.9, cool)) + EMBER * (1.0 - smoothstep(0.55, 1.0, d));
	return glow(c, 1.0 - smoothstep(0.30, 1.0, t));
}

// White for two frames, then rolling fire with a torn jade fringe, then smoke.
vec4 fireball(vec2 p, float t) {
	float r = length(p) + 0.0001;
	vec2 way = p / r;
	float seed = info.w * 31.0;
	vec2 roll = p * 2.7 / (0.55 + 0.7 * t) + vec2(seed, -t * 1.6);
	roll += (vec2(noise(p * 3.1 + seed), noise(p * 3.1 - seed)) - 0.5) * 1.6;
	float lump = noise(roll) * 0.52 + noise(roll * 2.3) * 0.30 + noise(roll * 5.1) * 0.18;
	float d = r / (0.32 + 0.50 * ease(t * 1.7)) + (0.5 - lump) * 1.35;
	float body = 1.0 - smoothstep(0.55, 0.92, d);
	float heat = (1.0 - d) * 0.9 + (lump - 0.42) * 1.5 + 0.55 - t * 2.3;
	vec3 fire = EMBER * smoothstep(0.02, 0.45, heat) + GOLD * 0.8 * smoothstep(0.50, 1.0, heat) + PALE * 0.35 * smoothstep(1.0, 1.35, heat);
	float ash = body * smoothstep(t * 1.1 - 0.35, t * 1.1, lump + 0.1) * (1.0 - smoothstep(0.55, 1.0, t)) * 0.80;
	vec4 c = vec4((fire * (0.45 + 0.9 * lump) + vec3(0.020, 0.019, 0.021) * (0.5 + lump)) * ash, ash);
	float jag = pow(noise(way * 6.0 + seed), 3.0);
	float flash = exp(-r * (9.0 - 11.0 * jag)) * (1.0 - smoothstep(0.05, 0.22, t));
	vec4 light = glow(PALE * 0.75 + GOLD * 0.9, flash) + glow(JADE, 0.9 * line(d - 0.95, 0.10) * (1.0 - smoothstep(0.12, 0.50, t)));
	return over(light, c) * (1.0 - smoothstep(0.93, 1.0, r));
}

// Gold cross with a diamond: a critical hit.
vec4 critical(vec2 p, float t) {
	vec2 q = vec2(p.x + p.y, p.y - p.x) * 0.7071;
	float fade = 1.0 - smoothstep(0.35, 1.0, t);
	float open = ease(t * 3.0);
	float beam = rays(q / vec2(0.35 + 0.65 * open), 30.0 + 45.0 * t) + rays(q.yx / vec2(0.35 + 0.65 * open), 30.0 + 45.0 * t);
	float gem = abs(p.x) + abs(p.y);
	float frame = line(gem - 0.34 - 0.40 * open, 0.075 - 0.045 * t);
	float heart = exp(-dot(p, p) * 26.0) * (1.0 - smoothstep(0.1, 0.5, t)) * (1.0 - info.z);
	return glow(PALE * (1.3 - info.z) * (beam * 0.9 + heart) + GOLD * (beam + frame * 1.25), fade);
}

// An eight-sided seal in the colour of the element that snaps shut: a countering hit.
vec4 counter(vec2 p, float t) {
	vec2 q = abs(p);
	float side = max(max(q.x, q.y), (q.x + q.y) * 0.7071);
	float edge = mix(0.92, 0.50, ease(t * 2.4));
	float a = atan(p.y, p.x) / 0.7854;
	float gate = smoothstep(0.10, 0.17, abs(fract(a) - 0.5));
	float fade = 1.0 - smoothstep(0.5, 1.0, t);
	float seal = line(side - edge, 0.055) + 0.75 * line(side - edge + 0.13, 0.045) * gate + 0.45 * line(side - edge + 0.23, 0.035) * (1.0 - gate);
	float snap = smoothstep(0.30, 0.42, t) * (1.0 - smoothstep(0.42, 0.9, t));
	vec3 c = tint * 1.35 * seal + (tint + PALE * 0.2) * snap * exp(-side * 5.5) * (1.0 - info.z);
	return glow(c, fade);
}

void fragment() {
	int role = int(info.x + 0.5);
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c;
	if (role == MUZZLE_DART) {
		c = muzzle_dart(face, t);
	} else if (role == MUZZLE_SHELL) {
		c = muzzle_shell(face, t);
	} else if (role == SHELL) {
		c = shell(face);
	} else if (role == SLASH) {
		c = slash(face, t);
	} else if (role == STAR) {
		c = star(face, t, GOLD);
	} else if (role == BLOW) {
		c = blow(face, t);
	} else if (role == FIREBALL) {
		c = fireball(face, t);
	} else if (role == CRITICAL) {
		c = critical(face, t);
	} else {
		c = counter(face, t);
	}
	ALBEDO = dye(c.rgb, hue);
	ALPHA = clamp(c.a, 0.0, 1.0);
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
