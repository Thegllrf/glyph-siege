// What lies on the board: the squares of an exercise book, arrows, rings. One MultiMesh for all, see ink.gd.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec4 own; // kind, value, strength, free
varying flat vec3 tint; // linear light
varying vec2 face; // -1 to 1, y towards the player before the turn

void vertex() {
	own = INSTANCE_CUSTOM;
	tint = COLOR.rgb;
	face = VERTEX.xz;
}

float band(float d, float w) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(w - aa, w + aa, abs(d));
}

// Three chevrons that run towards -y.
float chevrons(vec2 p, float count, float speed) {
	float along = (p.y - abs(p.x) * 0.75) * count + now * speed;
	return smoothstep(0.42, 0.5, abs(fract(along) - 0.5) + 0.12) * step(abs(p.x), 0.5);
}

// The square of a part that lies here. Its frame runs out clockwise with the time that is left.
vec4 paper(vec2 p, float share) {
	vec2 q = abs(p);
	float d = max(q.x, q.y);
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float hurry = share < 0.3 ? 0.55 + 0.45 * sin(now * 14.0) : 1.0;
	float frame = band(d - 0.92, 0.055) * mix(0.16, 1.3 * hurry, step(turn, share));
	float cross = max(band(p.x, 0.012), band(p.y, 0.012)) * step(0.5, fract(d * 7.0));
	float slant = max(band(p.x - p.y, 0.014), band(p.x + p.y, 0.014)) * step(0.5, fract(d * 7.0));
	float inside = step(d, 0.92);
	return over(glow(tint, frame + (cross + slant * 0.6) * 0.3 * inside), vec4(INK * 2.0, 1.0) * 0.82 * inside);
}

// Come here: a square that calls, with an arrow over the edge to the part.
vec4 goal(vec2 p, float near) {
	vec2 q = abs(p);
	float d = max(q.x, q.y);
	float beat = 0.5 + 0.5 * sin(now * 6.0);
	float corner = band(d - 0.9, 0.05) * mix(step(0.55, min(q.x, q.y)), 1.0, near);
	float fill = step(d, 0.9) * (0.10 + 0.10 * beat + 0.18 * near);
	float ray = step(d, 0.9) * smoothstep(0.55, 0.9, d) * 0.25 * beat;
	return over(glow(tint, corner * (1.0 + 0.5 * beat) + fill + ray), vec4(INK, 1.0) * 0.62 * step(d, 0.9));
}

vec4 arrow(vec2 p) {
	float v = chevrons(p, 1.5, 1.6) * smoothstep(1.0, 0.6, abs(p.y));
	return glow(tint * 1.3, v);
}

// The time a character still stands.
vec4 clock_ring(vec2 p, float share) {
	float r = length(p);
	float turn = fract(atan(p.x, -p.y) / TAU + 1.0);
	float hurry = share < 0.25 ? 0.5 + 0.5 * sin(now * 12.0) : 1.0;
	float lit = band(r - 0.88, 0.06) * mix(0.10, 1.1 * hurry, step(turn, share));
	float floor_ = (1.0 - smoothstep(0.2, 0.9, r)) * 0.35;
	return over(glow(tint, lit + floor_ * 0.4), vec4(INK, 1.0) * step(r, 0.9) * 0.45);
}

// How far it reaches: thin, for it is always there.
vec4 reach(vec2 p) {
	float r = length(p);
	float dash = step(0.45, fract((atan(p.y, p.x) / TAU + now * 0.01) * 36.0));
	return glow(tint, band(r - 0.985, 0.008) * (0.35 + 0.4 * dash) + smoothstep(0.75, 1.0, r) * step(r, 0.985) * 0.05);
}

// A wave that runs out to its real reach.
vec4 wave(vec2 p, float t) {
	float r = length(p);
	float front = 0.97 * (1.0 - pow(1.0 - t, 2.6));
	float behind = front - r;
	float fade = 1.0 - smoothstep(0.35, 1.0, t);
	float rough = noise(p / max(r, 0.001) * 6.0 + own.w * 17.0);
	float edge = smoothstep(-0.012, 0.004, behind) * (1.0 - smoothstep(0.01, 0.06 + 0.10 * rough, behind));
	float wake = smoothstep(0.0, 0.03, behind) * exp(-behind * 3.2) * 0.35;
	return glow(tint * (1.0 + 0.8 * (1.0 - t)), (edge * 1.4 + wake) * fade);
}

// Ground that stays changed for a while: ice, warmth, a shelter. Value is what is left of it.
vec4 ground(vec2 p, float left) {
	float r = length(p);
	float veins = 1.0 - smoothstep(0.0, 0.09, abs(noise(p * 5.0 + own.w * 9.0) * 0.65 + noise(p * 13.0) * 0.35 - 0.5));
	float body = (1.0 - smoothstep(0.90, 0.97, r));
	float rim = band(r - 0.93, 0.025);
	return over(glow(tint, (rim * 0.7 + veins * body * 0.22 + body * 0.08) * left), vec4(INK * 3.0, 1.0) * body * 0.12 * left);
}

// Where the mech stands, for it is easily lost in the crowd.
vec4 here(vec2 p) {
	float r = length(p);
	float turn = fract(atan(p.x, -p.y) / TAU + now * 0.12);
	float dash = smoothstep(0.02, 0.06, abs(fract(turn * 4.0) - 0.5));
	return over(glow(tint, band(r - 0.86, 0.06) * dash * 1.2), vec4(INK, 1.0) * 0.55 * band(r - 0.86, 0.12));
}

void fragment() {
	vec4 c;
	int kind = int(own.x + 0.5);
	switch (kind) {
		case 0: c = paper(face, own.y); break;
		case 1: c = goal(face, own.y); break;
		case 2: c = arrow(face); break;
		case 3: c = clock_ring(face, own.y); break;
		case 4: c = reach(face); break;
		case 5: c = wave(face, own.y); break;
		case 7: c = here(face); break;
		default: c = ground(face, own.y); break;
	}
	c *= own.z;
	ALBEDO = added(c.rgb, 1.0);
	ALPHA = dimmed(clamp(c.a, 0.0, 1.0));
}
