shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// A wall of fire for a lane (it follows `front` along its own X) and for the ring (it leaves the gap open).
#include "res://scene/renderer.gdshaderinc"
uniform float strength = 1.0;
uniform float rise = 2.0;
uniform float clock = 0.0;
uniform float front = 99.0;
uniform float way = 1.0;
uniform float board = 14.1; // Half its width, nothing burns beyond it.
uniform vec2 origin;
uniform float gap = 0.0;
uniform float half_gap = 0.0;
varying vec3 at;
varying vec2 spot;

void vertex() {
	at = VERTEX;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}

float grain(vec2 p) {
	vec2 a = floor(p), w = smoothstep(vec2(0), vec2(1), fract(p));
	return mix(mix(hash(a), hash(a + vec2(1, 0)), w.x),
		mix(hash(a + vec2(0, 1)), hash(a + vec2(1, 1)), w.x), w.y);
}

void fragment() {
	vec2 p = spot - origin;
	float a = abs(mod(atan(p.y, p.x) - gap + PI, TAU) - PI);
	if (max(abs(spot.x), abs(spot.y)) > board || a < half_gap || (front - at.x) * way < 0.0 && front < 90.0) {
		discard;
	}
	float h = clamp(at.y / rise + .5, 0.0, 1.0);
	float along = spot.x + spot.y;
	float tongue = grain(vec2(along * 1.7, h * 1.6 - clock * 5.0)) * .65 + grain(vec2(along * 4.3, h * 3.0 - clock * 8.0)) * .35;
	float fire = smoothstep(h * 1.05, h * 1.05 + .35, tongue + .28 * (1.0 - h)) * (1.0 - h);
	ALBEDO = mix(vec3(1.0, .10, .02), vec3(1.0, .62, .22), fire * fire) * fire * strength * 1.0;
	ALBEDO = added(ALBEDO, 1.0);
}
