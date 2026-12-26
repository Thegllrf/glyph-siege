shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// Lightning: one stroke from the sky or from enemy to enemy. The numbers in the transform are those of fx/stage.gd.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec4 info; // kind, share of the life, length, seed
varying flat vec4 hue;
varying flat float wide;
varying vec2 path; // metres along, metres across

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // half width, birth, life
	hue = hue_of(form);
	vec3 look = MODEL_MATRIX[1].xyz; // kind, -, seed
	vec3 beam = MODEL_MATRIX[2].xyz;
	float span = max(length(beam), .01);
	vec3 axis = beam / span;
	float t = (now - form.y) / form.z;
	info = vec4(look.x, t, span, look.z);
	wide = form.x;
	vec3 at = MODEL_MATRIX[3].xyz + axis * span * (VERTEX.x + .5);
	vec3 side = cross(axis, CAMERA_POSITION_WORLD - at);
	side = length(side) > .0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	at += side * VERTEX.y * 2. * form.x * step(0., t) * step(t, 1.);
	path = vec2(span * (VERTEX.x + .5), VERTEX.y * 2. * form.x);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.);
}

// Straight pieces between random points.
float jag(float x, float seed) {
	float k = floor(x);
	return mix(hash(vec2(k, seed)), hash(vec2(k + 1., seed)), x - k) - .5;
}

float course(float x, float seed) {
	return jag(x * .75, seed) * 1.15 + jag(x * 2.3, seed + 7.) * .42 + jag(x * 6.1, seed + 3.) * .13;
}

void fragment() {
	float t = info.y;
	// It finds its way twice: the second stroke is thinner and a little different.
	float again = step(.30, t);
	float seed = floor(info.w * 97.) + again * 11.;
	float x = path.x;
	float pinned = smoothstep(0., .8, info.z - x) * mix(1., smoothstep(0., .8, x), info.x) * wide / 1.5;
	float middle = course(x, seed) * pinned;
	float d = abs(path.y - middle);
	float light = again > .5 ? .75 * (1. - smoothstep(.45, 1., t)) : 1. - .6 * smoothstep(.05, .28, t);
	float drawn = step(x, info.z * clamp(t * 14. + .2, 0., 1.));
	float thin = mix(1., .7, info.x);
	vec3 c = PALE * 1.7 * (1. - smoothstep(.030, .085, d / thin)) + JADE * 1.3 * exp(-d * 9. / thin) + JADE * .16 * exp(-d * 2.6);
	// Two twigs that leave the stem on the way down and die out.
	for (int k = 0; k < 2; k++) {
		float from = info.z * (.28 + .30 * float(k) + .1 * hash(vec2(seed, float(k))));
		float side = k == 0 ? 1. : -1.;
		float run = x - from;
		float twig = course(from, seed) * pinned + side * run * .42 + jag(run * 3.1, seed + 20. + float(k)) * .3 * step(0., run);
		float left = step(0., run) * (1. - smoothstep(.4, 2.1, run)) * (1. - info.x);
		float e = abs(path.y - twig);
		c += (PALE * (1. - smoothstep(.012, .045, e)) + JADE * .7 * exp(-e * 14.)) * left;
	}
	vec4 g = glow(c * (1. - smoothstep(.75, 1., abs(path.y) / wide)), light * drawn);
	ALBEDO = dye(g.rgb, hue);
	ALPHA = g.a;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
