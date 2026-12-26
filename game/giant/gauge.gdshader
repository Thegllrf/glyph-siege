shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float level = 1.0;

void fragment() {
	vec2 inset = vec2(.012, .16);
	vec2 q = (UV - inset) / (1.0 - 2.0 * inset);
	float inside = step(0.0, q.x) * step(q.x, 1.0) * step(0.0, q.y) * step(q.y, 1.0);
	// Notches at the two points where plates fall off.
	float notch = step(abs(q.x - 1.0 / 3.0), .005) + step(abs(q.x - 2.0 / 3.0), .005);
	vec3 bar = mix(vec3(.05, .02, .02), vec3(.85, .035, .015), step(q.x, level));
	ALBEDO = mix(vec3(.013, .02, .025), bar, inside * (1.0 - min(notch, 1.0)));
	ALPHA = .9;
}
