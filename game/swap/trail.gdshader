shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Light behind and along a stroke that flies to its new place. See flight.gd: the transform holds the
// three points of the arc, how far the head and the tail of the light are, and its strength. A
// negative strength is the light along the stroke itself.
#include "res://fx/common.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

varying vec2 path; // 0 at the tail to 1 at the head, -1 to 1 across
varying flat float light;

void vertex() {
	vec3 state = MODEL_MATRIX[3].xyz;
	float u = VERTEX.x + 0.5;
	float t = mix(state.y, state.x, u);
	vec3 a = MODEL_MATRIX[0].xyz;
	vec3 b = MODEL_MATRIX[1].xyz;
	vec3 c = MODEL_MATRIX[2].xyz;
	vec3 at = mix(mix(a, b, t), mix(b, c, t), t);
	vec3 along = mix(b - a, c - b, t);
	vec3 side = cross(along, CAMERA_POSITION_WORLD - at);
	side = length(side) > 0.0001 ? normalize(side) : vec3(0.0);
	light = state.z;
	float wide = light > 0.0 ? 0.085 * (0.15 + 0.85 * u) : 0.13;
	at += side * VERTEX.y * 2.0 * wide * step(0.001, abs(light));
	path = vec2(u, VERTEX.y * 2.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float d = path.y * path.y;
	float mask;
	vec3 c;
	if (light > 0.0) {
		mask = light * path.x * (1.0 - d);
		c = mix(JADE * 1.1, PALE * 1.6, exp(-d * 9.0) * path.x);
	} else {
		float ends = smoothstep(0.0, 0.12, path.x) * smoothstep(1.0, 0.88, path.x);
		mask = -light * ends * (exp(-d * 14.0) + 0.22 * (1.0 - d));
		c = mix(JADE * 1.2, PALE * 2.0, exp(-d * 18.0) * -light);
	}
	ALBEDO = added(c * mask, 1.0);
	ALPHA = dimmed(mask * 0.35);
}
