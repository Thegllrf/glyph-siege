// Colours of the player's weapons and the noise that all effects share.
// Every effect writes premultiplied colour: light with little alpha, ink and smoke with little light.
const vec3 PALE = vec3(0.95, 1.12, 1.02);
const vec3 JADE = vec3(0.035, 0.86, 0.68);
const vec3 DEEP = vec3(0.008, 0.16, 0.135);
const vec3 GOLD = vec3(1.18, 0.66, 0.16);
const vec3 EMBER = vec3(1.35, 0.30, 0.035);
const vec3 INK = vec3(0.004, 0.012, 0.014);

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
