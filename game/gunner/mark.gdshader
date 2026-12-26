shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// The place of a cannon on a chess board: four corner brackets in a dashed ring.
// progress 0 to 1: a white ring closes in, and the shell lands when it reaches the centre. 1 to 2: the shock fades.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;
uniform vec3 tint : source_color = vec3(1.0, .05, .42);

float band(float d, float half_width) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float t = min(progress, 1.0);
	float shock = clamp(progress - 1.0, 0.0, 1.0);
	float dash = smoothstep(.18, .24, abs(sin(atan(p.y, p.x) * 6.0)));
	float rim = band(r - .925, .055) * dash;
	// Brackets that move in towards the centre.
	vec2 q = abs(p) - mix(.30, .13, t);
	float arm = step(max(q.x, q.y), .27);
	float bracket = max(band(q.x, .03) * step(-.03, q.y), band(q.y, .03) * step(-.03, q.x)) * arm;
	float hatch = step(.55, fract((p.x + p.y) * 3.0)) * .26;
	float disc = (.10 + .16 * t + hatch) * step(r, .94);
	float timer = band(r - .94 * (1.0 - t), .035);
	float inside = step(r, .985);
	float light = max(timer, bracket);
	float warn = max(max(rim, light), disc) * inside;
	float wave = (band(r - .30 - .62 * shock, .09) + .7 * (1.0 - shock)) * (1.0 - shock) * inside;
	float landed = step(1.0, progress);
	ALPHA = clamp(mix(warn, wave, landed), 0.0, 1.0);
	ALBEDO = mix(light_of(tint) * 1.25, vec3(1.5, 1.35, 1.4), mix(light, .45 * (1.0 - shock), landed));
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
