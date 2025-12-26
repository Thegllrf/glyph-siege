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

// Torn like dry ink, not a drawn circle. The empowered shell sends a second one after it.
vec4 ring(vec2 p, float t) {
	float r = length(p) + 0.0001;
	vec2 way = p / r;
	float seed = info.w * 20.0;
	float rough = noise(way * 5.0 + seed) * 0.55 + noise(way * 15.0 - seed + r * 3.0) * 0.45;
	float rays = noise(way * 24.0 + seed);
	float front = 0.90 * (1.0 - pow(1.0 - t, 3.2)) * (1.0 - 0.035 * rays);
	float behind = front - r;
	float fade = 1.0 - smoothstep(0.30, 1.0, t);
	float edge = smoothstep(-0.012, 0.004, behind) * (1.0 - smoothstep(0.006, 0.012 + 0.10 * rough * rough, behind));
	vec3 c = (JADE * 1.1 + PALE * 0.35 * (1.0 - t)) * edge * smoothstep(0.22, 0.62, rough);
	float late = 0.90 * (1.0 - pow(1.0 - clamp(t * 1.25 - 0.25, 0.0, 1.0), 3.2)) * 0.80 - r;
	c += JADE * info.z * step(0.2, t) * smoothstep(-0.01, 0.004, late) * (1.0 - smoothstep(0.004, 0.012 + 0.04 * rays * rays, late)) * rough;
	float wake = smoothstep(0.0, 0.03, behind) * exp(-behind * mix(3.0, 8.0, t));
	c += (EMBER + GOLD * 0.4 * (1.0 - t)) * wake * smoothstep(0.45, 0.85, rays * 0.65 + rough * 0.45) * (1.0 - smoothstep(0.1, 0.7, t)) * 1.3;
	float dust = smoothstep(0.0, 0.06, behind) * exp(-behind * 4.0) * rough * fade * 0.55;
	return over(glow(c, fade), vec4(INK * dust, dust));
}

// A splash of ink with glowing cracks that cool down.
vec4 scorch(vec2 p, float t) {
	float r = length(p) + 0.0001;
	vec2 way = p / r;
	float seed = info.w * 20.0;
	float splash = noise(way * 2.5 + seed) * 0.40 + noise(way * 8.0 - seed) * 0.35 + noise(way * 21.0 + seed) * 0.25;
	float d = r / (0.45 + 1.0 * splash * splash) + (noise(p * 7.0 + seed) - 0.5) * 0.30;
	float stain = (1.0 - smoothstep(0.55, 0.95, d)) * smoothstep(0.0, 0.04, t) * (1.0 - smoothstep(0.40, 1.0, t));
	float vein = 1.0 - smoothstep(0.0, 0.07, abs(noise(p * 5.0 + seed) * 0.7 + noise(p * 12.0 - seed) * 0.3 - 0.5));
	float heat = vein * (1.0 - smoothstep(0.4, 0.95, d)) * (1.0 - smoothstep(0.10, 0.55, t));
	return over(glow(EMBER * 1.2 + GOLD * 0.3 * (1.0 - t * 2.0), heat), vec4(INK, 1.0) * stain * 0.88);
}

void fragment() {
	float t = clamp(info.y, 0.0, 1.0);
	vec4 c = info.x < 0.5 ? ring(face, t) : scorch(face, t);
	ALBEDO = c.rgb;
	ALPHA = clamp(c.a, 0.0, 1.0);
}
