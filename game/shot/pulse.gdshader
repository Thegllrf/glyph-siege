shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Everything round: muzzle flashes, the shell, hits, the fireball and the marks of special hits.
// One instance is one quad that faces the camera, with +x along the shot on the screen.
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec4 info; // role, share of the life, power, seed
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
	vec3 look = MODEL_MATRIX[1].xyz; // role, power, seed
	vec3 aim = MODEL_MATRIX[2].xyz; // direction of the shot, way of the shell or colour of the counter
	vec3 at = MODEL_MATRIX[3].xyz;
	float t = (now - form.y) / form.z;
	int role = int(look.x);
	info = vec4(look.x, t, look.y, look.z);
	tint = aim;
	vec2 turn = vec2(1.0, 0.0);
	if (role < CRITICAL) {
		vec2 flat_aim = (VIEW_MATRIX * vec4(aim, 0.0)).xy;
		turn = length(flat_aim) > 0.001 ? normalize(flat_aim) : turn;
	}
	if (role == SHELL) {
		at += aim * clamp(t, 0.0, 1.0);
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

// Tongues of light that open towards +x.
vec4 muzzle(vec2 p, float t, vec3 body, vec3 rim, float petals) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float open = exp(-a * a * 1.5);
	float tongue = 0.30 + 0.62 * open * (0.62 + 0.38 * cos(a * petals + info.w * 6.0)) * ease(t * 2.5);
	float d = r / tongue;
	float fade = 1.0 - smoothstep(0.25, 1.0, t);
	vec3 c = body * (1.0 - smoothstep(0.35, 1.0, d)) + PALE * 1.3 * exp(-d * d * 9.0) * fade + rim * line(d - 0.92, 0.16);
	return glow(c, fade * (1.0 - smoothstep(0.95, 1.12, d)));
}

vec4 shell(vec2 p) {
	float r = length(p - vec2(0.18, 0.0));
	float lick = noise(vec2(p.x * 3.5 + info.y * 13.0, p.y * 7.0 + info.w * 9.0));
	float tail = (1.0 - smoothstep(0.08, 0.34, abs(p.y) * (1.0 + 0.6 * lick) - 0.10 * p.x)) * smoothstep(-1.0, 0.1, p.x) * step(p.x, 0.2);
	vec3 c = EMBER * (1.0 - smoothstep(0.24, 0.40, r)) * 1.1 + PALE * 1.2 * exp(-r * r * 90.0) + GOLD * 0.8 * exp(-r * r * 24.0);
	c += EMBER * tail * lick * 1.1;
	c += JADE * 1.35 * line(r - 0.42, 0.055) + JADE * 0.35 * exp(-abs(r - 0.42) * 14.0);
	return glow(c, 1.0 - smoothstep(0.85, 1.0, length(p)));
}

vec4 fireball(vec2 p, float t) {
	float r = length(p);
	float grow = 0.30 + 0.62 * ease(t * 1.5);
	float a = atan(p.y, p.x);
	float lumps = noise(vec2(cos(a), sin(a)) * 2.4 + info.w * 31.0 + r * 1.6 - t * 1.4) * 0.62
		+ noise(p * 6.5 + info.w * 17.0 - vec2(0.0, t * 2.4)) * 0.38;
	float d = r / grow + (lumps - 0.5) * 0.85;
	float body = 1.0 - smoothstep(0.62, 1.0, d);
	float hole = smoothstep(t * 1.15 - 0.28, t * 1.15, lumps + 0.25 * (1.0 - d));
	float heat = clamp((1.0 - d) * 1.5 + 0.35 - t * 2.1 + (lumps - 0.5), 0.0, 1.4);
	float flash = exp(-r * r * 11.0) * (1.0 - smoothstep(0.0, 0.16, t));
	vec3 fire = EMBER * smoothstep(0.0, 0.5, heat) + GOLD * smoothstep(0.35, 1.0, heat) * 0.9;
	float ash = body * hole * (1.0 - smoothstep(0.45, 1.0, t)) * 0.72;
	vec4 c = vec4((fire * 0.95 + vec3(0.022, 0.020, 0.021)) * ash, ash);
	float spikes = 0.55 + 0.45 * pow(noise(vec2(a * 4.0, info.w * 50.0)), 2.0) * 2.0;
	vec4 light = glow(PALE * 0.75 * exp(-r * r * 30.0) + GOLD * 1.5, flash * spikes);
	light += glow(JADE * 1.1, line(r - grow * 1.02, 0.03) * (1.0 - smoothstep(0.05, 0.30, t)));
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
	float heart = exp(-dot(p, p) * 26.0) * (1.0 - smoothstep(0.1, 0.5, t));
	return glow(PALE * 1.3 * (beam * 0.9 + heart) + GOLD * (beam + frame * 1.25), fade);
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
	vec3 c = tint * 1.35 * seal + (tint + PALE * 0.6) * snap * exp(-side * 5.5);
	return glow(c, fade);
}

void fragment() {
	int role = int(info.x + 0.5);
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c;
	if (role == MUZZLE_DART) {
		c = muzzle(face, t, GOLD, GOLD, 5.0);
	} else if (role == MUZZLE_SHELL) {
		c = muzzle(face, t, EMBER, JADE, 7.0);
	} else if (role == SHELL) {
		c = shell(face);
	} else if (role == SLASH) {
		c = slash(face, t);
	} else if (role == STAR) {
		c = star(face, t, GOLD);
	} else if (role == BLOW) {
		c = star(face, t, EMBER);
	} else if (role == FIREBALL) {
		c = fireball(face, t);
	} else if (role == CRITICAL) {
		c = critical(face, t);
	} else {
		c = counter(face, t);
	}
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
