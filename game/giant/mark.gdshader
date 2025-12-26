shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// progress 0 to 1: the area fills until the blow lands. 1 to 2: the shock fades.
#include "res://scene/renderer.gdshaderinc"
uniform float progress = 0.0;
uniform vec3 tint : source_color = vec3(1.0, .07, .02);

float band(float d, float half_width) {
	float aa = fwidth(d);
	return 1.0 - smoothstep(half_width - aa, half_width + aa, abs(d));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float fill = min(progress, 1.0);
	float shock = clamp(progress - 1.0, 0.0, 1.0);
	float angle = atan(p.y, p.x);
	// Eight teeth close in on the centre together with the fill.
	float tooth = 1.0 - smoothstep(.0, .02, abs(sin(angle * 4.0)) - (r - fill * .9) * .9);
	float rim = band(r - .965, .022);
	float front = band(r - fill * .94, .012);
	float disc = step(r, fill * .94) * (.20 + .22 * fill);
	float open = .10 + .22 * tooth * step(fill * .94, r) * (1.0 - fill);
	float warn = max(max(rim, front * .85), max(disc, open)) * step(r, .99);
	float wave = band(r - .25 - .7 * shock, .10) + .55 * (1.0 - shock);
	ALPHA = mix(warn, wave * (1.0 - shock) * step(r, .99), step(1.0, progress));
	ALBEDO = light_of(tint) * (1.3 + 1.6 * step(1.0, progress) * (1.0 - shock));
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
