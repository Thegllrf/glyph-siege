shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The dark face of the chess piece, with thin turned lines. It burns from the rim inwards with `rage`.
#include "res://scene/renderer.gdshaderinc"
uniform vec3 ember : source_color = vec3(1.0, .03, .01);
uniform float heat = 1.0;
uniform float rage = 0.0;
uniform float clock = 0.0;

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
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float aa = fwidth(r);
	float line = smoothstep(.012 + aa, .012, abs(r - .84)) + smoothstep(.006 + aa, .006, abs(r - .79));
	vec2 way = p / max(r, .01);
	float tongue = grain(way * 5.0 + vec2(r * 3.0 + clock * 1.6, 7.0)) * .6 + grain(way * 11.0 + vec2(3.0, r * 6.0 + clock * 3.1)) * .4;
	float fire = smoothstep(.0, .30, r - 1.02 + .62 * rage * tongue) * rage;
	ALBEDO = vec3(.016, .008, .012) + light_of(ember) * (.012 * heat * r * r + .05 * line + fire * .22 + fire * fire * .3);
	ALBEDO = shown(ALBEDO);
	// Solid, or the strokes of the player would not shine through it.
	if (r > .97) discard;
}
