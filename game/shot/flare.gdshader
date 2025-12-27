shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// Everything that flies along a shot: the sword wave of 車 and the cut that throws it, the darts and the
// spear of 馬, the smoke behind the shell of 炮. See stage.gd for the numbers in the transform.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec4 info; // kind, age, power, seed
varying flat vec4 hue;
varying flat vec3 size; // length of the shot, half width of the wave, seconds of flight
varying vec2 path; // metres along the shot, -1 to 1 across. The wave: across, metres from its front

const float SPEED = 95.0;
const float FADE = 0.13; // The wave dissolves at the end point.
const float TAIL = 2.3;

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // half width, birth, life
	hue = hue_of(form);
	vec3 look = MODEL_MATRIX[1].xyz; // kind, power, lane. For a cut: 4 + its turn about the shot, 10 more with power. For darts: metres to the first hit. For smoke: how much it hides halfway, height of its bow
	vec3 beam = MODEL_MATRIX[2].xyz;
	float age = now - form.y;
	// The weapon is above the enemies. A shot comes down to them early and then stays level.
	float drop = look.x < 3.5 && abs(look.x - 1.0) > 0.5 ? beam.y : 0.0;
	beam.y -= drop;
	float span = max(length(beam), 0.01);
	float alive = step(0.0, age) * step(age, form.z);
	vec3 axis = beam / span;
	vec3 at = MODEL_MATRIX[3].xyz;
	info = vec4(look.x, age, look.y, fract(form.y * 7.31 + abs(look.z)));
	size = vec3(span, form.x, form.z - FADE);
	if (look.x < 1.5) {
		// The plane of the cut holds the shot. It is the plane of the blade, but leans only so far from the one that
		// the camera sees best that it never turns its edge to the camera.
		info.z = step(9.0, look.y);
		float turn = look.y - 10.0 * info.z - 4.0;
		vec3 view = normalize(CAMERA_POSITION_WORLD - at);
		vec3 up = view - axis * dot(view, axis);
		up = length(up) > 0.05 ? normalize(up) : vec3(0.0, 1.0, 0.0);
		vec3 across = cross(axis, up);
		vec3 right = normalize(cross(axis, vec3(0.0, 1.0, 0.0)));
		float level = abs(dot(across, right));
		vec3 cut = right * cos(turn) + cross(right, axis) * sin(turn);
		float side = dot(cut, across) < 0.0 ? -1.0 : 1.0;
		float lean = clamp(atan(dot(cut, up), abs(dot(cut, across))), -0.95, 0.95);
		vec2 corner = VERTEX.xy * 2.0;
		if (look.x < 0.5) {
			float head = span * min(1.0, age / size.z);
			float settled = smoothstep(0.0, min(3.0, span), head);
			lean *= mix(1.0, 0.4, settled); // It leaves as the blade cuts and flattens to what it hits.
			across = across * side * cos(lean) + up * sin(lean);
			across = across * cos(0.42) - axis * sin(0.42); // Where the cut began it runs ahead.
			float half_length = form.x * mix(0.95, 1.25, level); // On the board as wide as the shot hits.
			size.y = half_length;
			float ahead = mix(-TAIL - half_length * 0.6, 0.25, VERTEX.y + 0.5);
			at += right * look.z * (1.0 - settled);
			at.y += drop * settled;
			at += (axis * (head + ahead) + across * corner.x * half_length * 1.06) * alive;
			path = vec2(corner.x * 1.06, ahead);
		} else {
			across = across * side * cos(lean) + up * sin(lean);
			at += (axis * corner.y + across * corner.x) * form.x * 1.15 * alive;
			path = corner * 1.15;
		}
	} else {
		vec2 reach = vec2(0.0, span);
		if (look.x < 3.5) {
			float head = age * SPEED;
			reach = clamp(vec2(head - (look.x < 2.5 ? 6.5 : 4.2), head), 0.0, span);
		}
		float x = mix(reach.x, reach.y, VERTEX.x + 0.5);
		at += axis * x;
		at.y += drop * clamp(x / clamp(look.y, 0.1, span), 0.0, 1.0);
		if (look.x > 3.5) {
			float u = x / span;
			at.y += 4.0 * look.z * u * (1.0 - u);
			axis = normalize(beam + vec3(0.0, 4.0 * look.z * (1.0 - 2.0 * u), 0.0));
		}
		vec3 side = cross(axis, CAMERA_POSITION_WORLD - at);
		side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
		// The four darts leave close together, spread and meet at the target.
		float spread = look.x > 2.5 && look.x < 3.5 ? look.z * (0.22 + 0.85 * sin(x / span * 3.1416)) : 0.0;
		at += side * (VERTEX.y * 2.0 * form.x + spread) * alive;
		path = vec2(x, VERTEX.y * 2.0);
	}
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

// Sharp and bright in front, then jade, then the dry hairs of the brush in ink.
vec4 wave(float u, float v) {
	float seed = info.w * 57.0;
	float bow = size.y * 0.62;
	float behind = -bow * u * u - v;
	float full = pow(max(0.0, 1.0 - u * u), 0.75);
	float thick = (0.36 + 0.10 * info.z) * full + 0.02;
	float gone = clamp((info.y - size.z) / FADE, 0.0, 1.0);
	float hair = noise(vec2(u * 15.0 + seed, behind * 0.7)) * 0.6 + noise(vec2(u * 38.0, behind * 1.5 + seed)) * 0.4;
	float front = smoothstep(-0.03, 0.02, behind) * step(abs(u), 0.985);
	float flown = info.y / size.z * size.x;
	float room = smoothstep(0.0, 0.5, flown - behind); // Nothing behind the blade that threw it.

	float core = front * (1.0 - smoothstep(0.03, 0.11 * full + 0.04, behind)) * full;
	float body = front * (1.0 - smoothstep(thick * 0.25, thick * (0.8 + 0.5 * hair), behind));
	vec3 c = PALE * 1.35 * core + JADE * 1.1 * body + JADE * 0.45 * exp(-abs(behind) * 7.0) * full;
	float tips = smoothstep(0.62, 0.80, abs(u)) * (1.0 - smoothstep(0.98, 1.05, abs(u)));
	float fleck = smoothstep(0.66, 0.80, noise(vec2(u * 26.0 + seed, behind * 7.0 - flown * 1.5)));
	c += GOLD * 1.5 * tips * fleck * front * (1.0 - smoothstep(0.25, 0.95, behind));

	float far = behind / (TAIL * (0.35 + 0.65 * full));
	float dry = smoothstep(far * 0.80 + 0.12, far * 0.80 + 0.26, hair) * smoothstep(thick * 0.3, thick, behind) * smoothstep(0.08, 0.35, full);
	float ink = dry * (1.0 - smoothstep(0.55, 1.0, far)) * room * 0.78;
	c += JADE * 0.40 * dry * (1.0 - smoothstep(0.0, 0.40, far)) * room;

	float left = smoothstep(gone * 1.1 - 0.25, gone * 1.1, hair);
	vec4 wet = vec4(mix(DEEP * 0.8, INK, smoothstep(0.0, 0.7, far)) * ink, ink);
	return over(glow(c, (1.0 - gone) * left), wet * left);
}

// The cut at the blade: an arc around its hand. The shot falls on the middle of the cut, so half of it is there at once.
vec4 swing(vec2 p) {
	float t = info.y / (size.z + FADE);
	float r = length(p);
	float a = atan(p.x, p.y); // 0 along the shot, positive where the blade goes
	float turn = (a + 1.15) / 2.4; // 0 where the cut begins, 1 where it ends
	float drawn = 1.0 - smoothstep(0.0, 0.08, turn - 1.0 + 0.5 * pow(max(0.0, 1.0 - info.y / 0.13), 2.5));
	float inside = step(0.0, turn) * step(turn, 1.0) * drawn;
	float hair = noise(vec2(r * 26.0 + info.w * 40.0, a * 1.6));
	float thick = 0.42 / max(1.4, size.y) * smoothstep(0.0, 0.55, turn) * (1.0 - 0.55 * smoothstep(0.75, 1.0, turn)) + 0.01;
	float d = (1.0 - r) / thick;
	float band = smoothstep(-0.10, 0.04, d) * (1.0 - smoothstep(0.55, 0.75 + 0.35 * hair, d));
	band *= smoothstep(turn * 0.9 - 0.45, turn * 0.9 - 0.1, hair);
	float light = 1.0 - smoothstep(0.30, 0.85, t);
	vec3 c = JADE * band + PALE * 1.2 * line(d - 0.06, 0.16) * (1.0 - smoothstep(0.15, 0.6, t)) + GOLD * info.z * line(d - 0.86, 0.12) * band;
	float ink = band * smoothstep(0.2, 0.6, t) * (1.0 - smoothstep(0.6, 1.0, t)) * 0.5;
	return over(glow(c, inside * light), vec4(mix(INK, DEEP, 0.4) * ink, ink) * inside);
}

// The spear of the piercing volley, with rings of dust that its head leaves in the air.
vec4 spear(float x, float y) {
	float back = (info.y * SPEED - x) / 6.5;
	float width = smoothstep(0.0, 0.20, back) * (1.0 - 0.75 * smoothstep(0.18, 0.30, back)) + 0.10 * (1.0 - back);
	float d = abs(y) / max(width, 0.02);
	float hair = noise(vec2(back * 9.0 + info.w * 30.0, y * 13.0));
	vec3 c = GOLD * exp(-d * d * 2.6) * (0.75 + 0.5 * hair) + PALE * 1.35 * exp(-d * d * 22.0) + GOLD * line(d - 0.85, 0.18);
	float dust = exp(-y * y * 5.0) * smoothstep(back * 1.1, back * 1.1 + 0.25, hair) * smoothstep(0.2, 0.4, back) * 0.45;
	return glow(c * (1.0 - smoothstep(0.35, 1.0, back)) + GOLD * dust, step(0.0, back) * (1.0 - smoothstep(0.9, 1.0, abs(y))));
}

vec4 dart(float x, float y) {
	float back = (info.y * SPEED - x) / 4.2;
	float width = (1.0 - back) * smoothstep(0.0, 0.10, back);
	float d = abs(y) / max(width, 0.02);
	float fade = 1.0 - smoothstep(0.0, 1.0, back);
	vec3 c = GOLD * exp(-d * d * 2.4) + PALE * 1.4 * exp(-d * d * 16.0) * (1.0 - smoothstep(0.1, 0.62, back));
	return glow(c, fade * step(0.0, back) * (1.0 - smoothstep(0.86, 1.0, abs(y))));
}

vec4 smoke(float x, float y) {
	float u = x / size.x;
	float since = info.y - u * 0.10 - 0.02;
	float t = clamp(since / 0.34, 0.0, 1.0);
	float puff = noise(vec2(x * 1.5 + info.w * 40.0, y * 1.6 + info.y * 1.8)) * 0.65 + noise(vec2(x * 4.2, y * 4.0 - info.y * 3.0)) * 0.35;
	float d = abs(y + (puff - 0.5) * 0.55) / (0.34 + 0.46 * t);
	float seen = 1.0 - info.z * smoothstep(0.10, 0.30, u) * (1.0 - smoothstep(0.92, 1.0, u));
	float body = (1.0 - smoothstep(0.55, 1.0, d)) * smoothstep(0.0, 0.02, since) * smoothstep(0.0, 0.12, u) * seen;
	float ash = body * smoothstep(t * 1.05 - 0.22, t * 1.05, puff) * 0.46;
	float heat = exp(-d * d * 7.0) * (1.0 - smoothstep(0.0, 0.10, since)) * smoothstep(0.0, 0.02, since) * seen;
	vec4 hot = glow(EMBER * 1.2 + GOLD * exp(-d * d * 26.0) + JADE * 0.55 * line(d - 0.86, 0.16), heat + 0.25 * body * (1.0 - smoothstep(0.0, 0.09, since)));
	return over(hot, vec4(vec3(0.030, 0.030, 0.032) * ash, ash));
}

void fragment() {
	vec4 c;
	if (info.x < 0.5) {
		c = wave(path.x, path.y);
	} else if (info.x < 1.5) {
		c = swing(path);
	} else if (info.x < 2.5) {
		c = spear(path.x, path.y);
	} else if (info.x < 3.5) {
		c = dart(path.x, path.y);
	} else {
		c = smoke(path.x, path.y);
	}
	ALBEDO = dye(c.rgb, hue);
	ALPHA = c.a;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
