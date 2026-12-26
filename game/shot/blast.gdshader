shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// On the ground: the pressure ring of an explosion, which stops at its real radius, and the scorch.
// Drawn before all warnings of the enemies, so it never covers them.
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec4 info; // kind, share of the life, power, seed
varying vec2 face;

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // half size, birth, life
	vec3 look = MODEL_MATRIX[1].xyz; // kind, power, seed
	float t = (now - form.y) / form.z;
	info = vec4(look.x, t, look.y, look.z);
	vec3 at = MODEL_MATRIX[3].xyz + vec3(VERTEX.x, 0.0, VERTEX.y) * form.x * step(0.0, t) * step(t, 1.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	face = VERTEX.xy;
}

vec4 ring(vec2 p, float t) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float rough = noise(vec2(a * 5.0 + info.w * 20.0, t * 2.0)) * 0.6 + noise(vec2(a * 17.0, r * 5.0 + info.w * 9.0)) * 0.4;
	float front = 0.90 * (1.0 - pow(1.0 - t, 3.2));
	float behind = front - r;
	float fade = 1.0 - smoothstep(0.35, 1.0, t);
	vec3 c = (JADE * 1.05 + PALE * 0.35 * (1.0 - t)) * line(behind, 0.024) * (0.55 + 0.6 * rough);
	c += JADE * info.z * line(behind - 0.075, 0.012) * 0.6;
	float wake = smoothstep(0.0, 0.03, behind) * exp(-behind * mix(4.0, 9.0, t));
	c += EMBER * wake * smoothstep(0.25, 0.75, rough) * (1.0 - smoothstep(0.1, 0.8, t)) * 1.1;
	float dust = smoothstep(0.0, 0.05, behind) * exp(-behind * 5.0) * rough * fade * 0.30;
	return over(glow(c, fade), vec4(INK * dust, dust));
}

vec4 scorch(vec2 p, float t) {
	float r = length(p);
	float a = atan(p.y, p.x);
	float seed = info.w * 20.0;
	float splash = noise(vec2(a * 3.0 + seed, 1.0)) * 0.5 + noise(vec2(a * 9.0 + seed, 5.0)) * 0.3 + noise(p * 5.0 + seed) * 0.4;
	float d = r / (0.42 + 0.50 * splash);
	float stain = (1.0 - smoothstep(0.55, 1.0, d)) * smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.35, 1.0, t));
	float vein = 1.0 - smoothstep(0.02, 0.10, abs(noise(p * 6.0 + seed) - 0.5));
	float heat = vein * (1.0 - smoothstep(0.3, 0.9, d)) * (1.0 - smoothstep(0.05, 0.45, t));
	return over(glow(EMBER * 0.9, heat), vec4(INK, 1.0) * stain * 0.72);
}

void fragment() {
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c = info.x < 0.5 ? ring(face, t) : scorch(face, t);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
