// Colours of the player's weapons and the noise that all effects share.
// Every effect writes premultiplied colour: light with little alpha, ink and smoke with little light.
const vec3 PALE = vec3(0.95, 1.12, 1.02);
const vec3 JADE = vec3(0.035, 0.86, 0.68);
const vec3 DEEP = vec3(0.008, 0.16, 0.135);
const vec3 GOLD = vec3(1.18, 0.66, 0.16);
const vec3 EMBER = vec3(1.35, 0.30, 0.035);
const vec3 INK = vec3(0.004, 0.012, 0.014);
// 金 木 水 火 土. Deeper than on the HUD, because the core of every effect is white.
const vec3 HUES[5] = { vec3(1.25, 0.86, 0.14), vec3(0.10, 1.00, 0.10), vec3(0.03, 0.34, 1.35), vec3(1.40, 0.16, 0.03), vec3(0.85, 0.34, 0.06) };

// An effect in the colour of an element carries it in its life: 8 seconds more for each. See stage.gd.
vec4 hue_of(inout vec3 form) {
	int n = int(form.z / 8.0);
	form.z -= float(n) * 8.0;
	return n == 0 ? vec4(0.0) : vec4(HUES[n - 1], 1.0);
}

// White stays white, all the rest takes the colour.
vec3 dye(vec3 c, vec4 hue) {
	float light = max(c.r, max(c.g, c.b));
	float white = min(c.r, min(c.g, c.b)) / max(light, 0.001);
	return mix(c, hue.rgb * light, hue.a * (1.0 - white));
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f *= f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + 1.0), f.x), f.y);
}

float line(float d, float w) {
	return 1.0 - smoothstep(w * 0.35, w, abs(d));
}

// Light over ink: a little alpha keeps overlapping shots below white.
vec4 glow(vec3 light, float amount) {
	light *= max(amount, 0.0);
	return vec4(light, 0.5 * clamp(max(light.r, max(light.g, light.b)), 0.0, 1.0));
}

vec4 over(vec4 top, vec4 below) {
	return top + below * (1.0 - top.a);
}
