shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled, depth_draw_never;
// The path of the next bolt. The width of the strip says how close the shot is:
// it grows while the crossbow aims and stands still at full width before the shot.
#include "res://scene/renderer.gdshaderinc"
varying float width;
varying float along;

void vertex() {
	width = length(MODEL_MATRIX[0].xyz);
	along = UV.y * length(MODEL_MATRIX[2].xyz);
}

void fragment() {
	float x = abs(UV.x * 2. - 1.);
	float ready = smoothstep(.30, .40, width);
	float rim = smoothstep(.62, .74, x);
	float arrow = step(.5, fract(along * .9 + x * .22));
	float body = mix(.26 + .34 * arrow, .85, ready);
	ALBEDO = mix(vec3(.62, .03, .012), vec3(.92, .035, .012), ready);
	ALPHA = max(rim, body) * .9;
	ALPHA = cover(ALBEDO, ALPHA);
	ALBEDO = shown(ALBEDO);
}
