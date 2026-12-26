shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A mark of the dragon once more, over the crowd that hides the board. The stone, the core and the machine of
// the player write a stencil and stay as they are, see pilot/through.gdshader.
stencil_mode read, compare_equal, 0;
#include "res://scene/renderer.gdshaderinc"
uniform int shape = 0; // 0: a strip along X, size = (length, half its width), but not over the dragon at its start. 1: a fan around X, from radius size.x to size.y. 2: a disc.
uniform vec2 size;
uniform float angle = 0.0; // Half of the fan.
uniform float progress = 0.0; // As in the mark.
varying vec2 at;
varying vec2 spot;

void vertex() {
	at = VERTEX.xz;
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float r = length(at);
	float edge = size.x - r; // Metres to the closest edge.
	if (shape == 0) {
		edge = min(size.y - abs(at.y), min(at.x - 2.6, size.x - at.x));
	} else if (shape == 1) {
		edge = min((angle - abs(atan(at.y, at.x))) * r, min(r - size.x, size.y - r));
	}
	if (edge < 0. || max(abs(spot.x), abs(spot.y)) > 14.15) {
		discard;
	}
	float rim = 1. - smoothstep(.10, .16, edge);
	float shine = min(progress, 1.) * clamp(2. - progress, 0., 1.);
	ALBEDO = vec3(1.4, .10, .03) + vec3(.5, .30, .08) * rim;
	ALPHA = cover(ALBEDO, (.16 + .16 * shine + .55 * rim) * clamp(2. - progress, 0., 1.));
	ALBEDO = shown(ALBEDO);
}
