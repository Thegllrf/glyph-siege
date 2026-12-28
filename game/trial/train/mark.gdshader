shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// What lies under a letter: a soft shade that sets it on the board, and a ring that runs out with its time.
// INSTANCE_CUSTOM: how much of the ring is left, how strongly it calls, how dark the shade is.
#include "res://scene/renderer.gdshaderinc"
varying flat vec4 own;
varying flat vec3 tint;
varying vec2 at;

void vertex() {
	own = INSTANCE_CUSTOM;
	tint = pow(COLOR.rgb, vec3(2.2));
	at = VERTEX.xz;
}

void fragment() {
	float r = length(at);
	if (r > 1.) {
		discard;
	}
	float round_ = fract(atan(at.x, -at.y) / TAU);
	float soft = fwidth(r) * 1.2;
	float band = smoothstep(.62 - soft, .62, r) * (1. - smoothstep(.72, .72 + soft, r));
	float ring = band * mix(.16, 1., step(round_, own.x));
	float beat = fract(TIME * 1.3);
	float call = own.y * (1. - smoothstep(0., .10, abs(r - .30 - beat * .68))) * (1. - beat);
	float shade = own.z * (1. - smoothstep(.10, .60, r));
	float light = max(ring, call);
	ALBEDO = mix(vec3(0.), tint * (1. + own.y * 1.2), step(.01, light));
	ALPHA = clamp(max(light, shade), 0., 1.);
	ALPHA = mix(ALPHA, cover(ALBEDO, ALPHA), step(.01, light));
	ALBEDO = shown(ALBEDO);
}
