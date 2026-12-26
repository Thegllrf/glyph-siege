shader_type spatial;
render_mode skip_vertex_transform;
// Paint and movement of the cinnabar army. blender/xuan/army.py says what the vertex channels mean and
// writes the joints; foes/army.gd hands them over, foes/trooper.gd says what the machine is doing.
const int JOINTS = 20;
const int CHANNELS = 9;	// sin and cos of the step, bob, idle, warn, strike, hit, fall, and roll that never stops
uniform vec4 joint[JOINTS];	// where it turns and the joint it hangs on, -1 for none
uniform float phase[JOINTS];	// of the step
uniform vec3 turns[JOINTS * CHANNELS];	// axis times angle
uniform vec3 slides[JOINTS * CHANNELS];
uniform float ground = 1.;	// of the pivot above the board
uniform float tempo = 8.5;
uniform float stride = .15;
uniform float step_height = .12;
uniform float flutter = .1;
// How far it is winding up, striking, hurt and broken, 0 to 1 each.
instance uniform vec4 act = vec4(0.);
// How much it walks, where it heads, and a number of its own so that no two walk in step.
instance uniform vec3 gait = vec3(1., 0., 0.);
// Machines nearer to the lens than the mech glow less, or the front row hides the fight behind it.
// The mech stands 13 m away in the low camera. In the high one nothing comes this close.
uniform float front = .65;
varying vec3 spot;
varying vec2 margin;	// Distance to the edge of the plate, and that of its middle.
varying flat float dim;
varying flat float lit;

#include "res://foes/iron.gdshaderinc"
#include "res://foes/plate.gdshaderinc"
#include "res://foes/element.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

vec3 spin(vec3 p, vec3 by) {
	float a = length(by);
	if (a < .0001) return p;
	vec3 k = by / a;
	return p * cos(a) + cross(k, p) * sin(a) + k * dot(k, p) * (1. - cos(a));
}

vec3 yawed(vec3 p, float a) {
	return vec3(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a));
}

void vertex() {
	spot = VERTEX;
	margin = CUSTOM0.xy;
	int at = int(UV2.x + .5);
	float beat = TIME * tempo + gait.z;
	float idle = sin(TIME * 2.3 + gait.z * 3.);
	float pace = gait.x * (1. - act.w);
	float channel[CHANNELS] = {sin(beat) * pace, cos(beat) * pace, cos(beat * 2.) * pace, idle, act.x, act.y, act.z, act.w, mod(TIME * 2.6, TAU)};
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	int root = at;
	for (int i = at, hops = 0; i >= 0 && hops < 4; hops++) {
		vec3 by = vec3(0.), slide = vec3(0.);
		for (int k = 0; k < CHANNELS; k++) {
			by += turns[i * CHANNELS + k] * channel[k];
			slide += slides[i * CHANNELS + k] * channel[k];
		}
		if (i == 1) slide = yawed(slide, gait.y);	// The character moves with the body.
		p = spin(p - joint[i].xyz, by) + joint[i].xyz + slide;
		n = spin(n, by);
		root = i;
		i = int(joint[i].w);
	}
	vec3 origin = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 board = origin - vec3(0., ground * size, 0.);
	if (root == 1) {
		// The strokes fly off when it breaks, see fx/shatter.gd.
		if (at == 2) p = mix(p, joint[2].xyz, smoothstep(0., .12, act.w));
		float glance = .30 * sin(gait.y);
		p = (MODEL_MATRIX * vec4(yawed(p, glance), 1.)).xyz;
		n = mat3(MODEL_MATRIX) * yawed(n, glance);
	} else {
		float foot = max(0., UV2.y);
		float own = beat + phase[at];
		vec3 planted = VERTEX + vec3(0., max(0., cos(own)) * step_height, sin(own) * stride) * pace;
		p = mix(p, planted, foot * (1. - act.w));
		p = board + yawed(p + vec3(0., ground, 0.), gait.y) * size;
		n = yawed(n, gait.y);
	}
	p.y = max(p.y, board.y + .03 * size) - smoothstep(.55, 1., act.w) * 1.4 * size;
	float loose = max(0., -UV2.y);
	if (loose > 0.) p += drift(p, TIME + gait.z, loose, pace, gait.y) * flutter * size;
	dim = 1. - front * (1. - smoothstep(9.6, 12.6, -(VIEW_MATRIX * vec4(board, 1.)).z));
	lit = (1. + act.x * .8 + act.y * .5) * (1. - act.w * .85);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

void fragment() {
	Iron m = iron(spot, COLOR.rgb, vec2(min(UV.x, .7), UV.y), dot(NORMAL, VIEW));
	vec3 grid = fwidth(spot);
	if (UV.x > .3 && UV.x < 1.5 && UV.y < .5) m = plated(m, spot, COLOR.rgb, margin, max(grid.x, max(grid.y, grid.z)), UV.x);
	else if (UV.x > 1.5) m = element(m, spot, COLOR.rgb, UV, TIME, dot(NORMAL, VIEW));
	ALBEDO = m.albedo * dim;
	METALLIC = m.metallic;
	ROUGHNESS = m.roughness;
	SPECULAR = .5 * dim;
	EMISSION = m.light * dim * lit + act.z * (vec3(1., .30, .12) * .28 + m.albedo * .5);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
