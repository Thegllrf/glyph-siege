shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft puffs of dust and smoke: a quad that turns to the camera, torn by the shared noise.
#include "res://scene/renderer.gdshaderinc"
uniform sampler2D tile : repeat_enable, filter_linear_mipmap;
varying vec4 tone;
varying float own;
varying float level;
void vertex() {
	own = fract(float(INSTANCE_ID) * .618);
	tone = COLOR;
	float grow = length(MODEL_MATRIX[0].xyz);
	float turn = own * 6.28;
	vec2 c = VERTEX.xy;
	c = vec2(c.x * cos(turn) - c.y * sin(turn), c.x * sin(turn) + c.y * cos(turn));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(grow, 0., 0., 0.), vec4(0., grow, 0., 0.), vec4(0., 0., grow, 0.), MODEL_MATRIX[3]);
	VERTEX = vec3(c, 0.);
	level = (INV_VIEW_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.)).y;
}
void fragment() {
	vec2 q = UV - .5;
	float round_ = 1. - smoothstep(.05, .5, length(q));
	float torn = texture(tile, UV * .38 + own * 3.7).r * .7 + texture(tile, UV * .9 + own).r * .3;
	float a = tone.a * round_ * smoothstep(.18, .85, torn * .8 + round_ * .45);
	// The low sun is on the left.
	ALBEDO = tone.rgb * mix(.62, 1.35, smoothstep(.35, -.35, q.x + q.y * .6));
	a *= smoothstep(.02, .55, level);
	ALPHA = cover(ALBEDO, a);
	ALBEDO = shown(ALBEDO);
}
