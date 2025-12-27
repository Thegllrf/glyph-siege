shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// On the board, below everybody: the lane that a shot goes through, or the ring that it hits.
#include "res://scene/renderer.gdshaderinc"
uniform vec3 tint : source_color;
uniform vec2 size = vec2(2.0, 16.0); // Metres, across and along.
uniform float wide = 0.55; // Half of the lane, or the radius of the ring.
uniform float ring = 0.0; // 1: a ring.
uniform float lit = 0.0; // Flares up with every shot.

float line(float d, float half_width) {
	float aa = max(fwidth(d), 0.001);
	return 1.0 - smoothstep(half_width, half_width + aa * 1.5, abs(d));
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float along = (1.0 - UV.y) * size.y;
	// The lane begins in front of the mech and is lost towards its end.
	float near = smoothstep(1.35, 2.1, along);
	float far = 1.0 - smoothstep(0.35, 1.0, along / size.y);
	float side = abs(p.x) - wide;
	float lane = line(side, 0.018) * mix(0.35, 0.9, far) + step(side, 0.0) * 0.07 * far;
	lane += line(along - size.y + 0.12, 0.03) * step(side, 0.0) * 0.8;
	lane *= near;
	// The ring has four gaps, so that nobody takes it for the closed rings of the enemies.
	float r = length(p);
	float turn = atan(p.y, p.x);
	float open = smoothstep(0.10, 0.16, abs(sin(turn * 2.0)));
	float hoop = line(r - wide, 0.03) * open + line(r - wide * 0.94, 0.012) * open * 0.5;
	// Little marks inside at the gaps. No red filling: that is how the blows of the enemies look.
	hoop += line(p.x * p.y / max(r, 0.01), 0.02) * step(wide * 0.86, r) * step(r, wide * 1.04);
	ALBEDO = light_of(tint) * (1.0 + 0.35 * lit);
	ALPHA = clamp(mix(lane, hoop, ring) * (0.75 + 0.2 * lit), 0.0, 1.0);
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
