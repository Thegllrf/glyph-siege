shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, shadows_disabled, fog_disabled, depth_draw_never;
// The fire of the breath: a tube that leaves the mouth, bends down to the board and runs over it.
#include "res://scene/renderer.gdshaderinc"
uniform float strength = 1.0;
uniform float clock = 0.0;
uniform float reach = 17.0;
uniform vec3 mouth;
uniform vec3 root;
uniform vec2 ray;
varying float along;
varying float around;

float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}

float grain(vec2 p, float wrap) {
	vec2 a = floor(p), w = smoothstep(vec2(0), vec2(1), fract(p));
	float x0 = mod(a.x, wrap), x1 = mod(a.x + 1., wrap);
	return mix(mix(hash(vec2(x0, a.y)), hash(vec2(x1, a.y)), w.x),
		mix(hash(vec2(x0, a.y + 1.)), hash(vec2(x1, a.y + 1.)), w.x), w.y);
}

void vertex() {
	along = .5 - VERTEX.y;
	around = UV.x;
	vec3 forward = vec3(ray.x, 0., ray.y);
	vec3 low = root + forward * min(reach, 6.) * .75 + vec3(0., .4, 0.);
	vec3 end = root + forward * reach + vec3(0., .9, 0.);
	float t = along;
	vec3 middle = mix(mix(mouth, low, t), mix(low, end, t), t);
	vec3 run = normalize(mix(low - mouth, end - low, t) + forward * .001);
	vec3 side = normalize(cross(vec3(0., 1., 0.), run));
	float wide = mix(.16, 1.65, t);
	VERTEX = middle + (side * VERTEX.x + cross(run, side) * VERTEX.z) * wide;
	NORMAL = side * NORMAL.x + cross(run, side) * NORMAL.z;
}

void fragment() {
	float face = abs(dot(NORMAL, VIEW));
	float flow = clock * 9.;
	float n = grain(vec2(around * 8., along * 9. - flow), 8.) * .6 + grain(vec2(around * 16., along * 22. - flow * 2.1), 16.) * .4;
	float body = smoothstep(.0, .85, face) * smoothstep(along * .55, along * .55 + .45, n + .30);
	body *= smoothstep(1., .82, along) * smoothstep(0., .02, along);
	vec3 fire = mix(vec3(1., .10, .015), vec3(1.1, .46, .10), body * body * (1. - .5 * along));
	ALBEDO = added(fire * body * strength * mix(.80, 1.15, smoothstep(.1, .4, along)), 1.);
	// It covers a part of the red mark below it, or both together would turn yellow.
	ALPHA = dimmed(.75 * body * strength);
}
