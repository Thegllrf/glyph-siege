shader_type spatial;
render_mode skip_vertex_transform;
stencil_mode write, 2;
// The crowd in lacquer. The strokes are the machine, nothing is carried in front of a body. blender/bone/ink.py (class Trooper) writes the joints, foes/army.gd hands
// them over, foes/trooper.gd says what the machine is doing. A model stands on the board at y = 0.
// CUSTOM0: the joint, and how far the corner belongs to a foot on the board; negative: how loose it is.
#define BOUND // The short games hold enemies fast and show it.
#include "res://bone/lacquer.gdshaderinc"
const int JOINTS = 20;
const int ALWAYS = 5;	// The others are 0 most of the time.
const int CHANNELS = 9;	// sin and cos of the step, bob, idle, roll that never stops, warn, strike, hit, fall
uniform vec4 joint[JOINTS];	// Where it turns and the joint it hangs on, -1 for none.
uniform float phase[JOINTS];	// Of the step.
uniform int posed[JOINTS];	// 0: it only goes along. 2: a wheel.
uniform vec3 turns[JOINTS * CHANNELS];	// Axis times angle.
uniform vec3 slides[JOINTS * CHANNELS];
uniform float tempo = 8.5;
uniform float stride = .15;
uniform float step_height = .12;
uniform float flutter = .1;
uniform float glance = .5;	// How far the character turns to where it walks. It has to stay readable.
uniform float front = .55;	// How far it darkens when it comes between the lens and the mech.
// How far it is winding up, striking, hurt and broken, 0 to 1 each. Broken counts up from -1 while the
// machine is put together. Then how much it walks, where it heads, a number of its own, and how far it went.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform sampler2D crowd : filter_nearest;	// See foes/crowd.gd.
uniform int slot = 0;
#else
instance uniform vec4 own_act = vec4(0.);
instance uniform vec4 own_gait = vec4(1., 0., 0., 0.);
#endif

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
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 act = texelFetch(crowd, ivec2(0, slot), 0);
	vec4 gait = texelFetch(crowd, ivec2(1, slot), 0);
#else
	vec4 act = own_act;
	vec4 gait = own_gait;
#endif
	// Above 1 it is not hurt but held, in ice from 2 on, tied in green from 4 on. See trial/bond.gd.
	float tie = act.z > 3.2 ? 4. : (act.z > 1.5 ? 2. : 0.);
	if (tie > 0.) act.z = max(0., act.z - tie);
	bound = vec4(tie > 3. ? vec3(.10, .85, .16) : vec3(.07, .46, 1.), tie > 0. ? .92 : 0.);
	int at = int(CUSTOM0.x + .5);
	float beat = TIME * tempo + gait.z;
	float idle = sin(TIME * 2.3 + gait.z * 3.);
	float fall = max(act.w, 0.);
	float birth = max(-act.w, 0.);
	float pace = gait.x * (1. - fall) * (1. - birth);
	// It lies on the board at .55 and then sinks.
	float channel[CHANNELS] = {sin(beat) * pace, cos(beat) * pace, cos(beat * 2.) * pace, idle, mod(TIME * 2.6, TAU), act.x, act.y, act.z, min(1., fall / .55)};
	int channels = act.x + act.y + act.z + fall > 0. ? CHANNELS : ALWAYS;
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float yaw = 0.;
	for (int i = at, hops = 0; i >= 0 && hops < 5; hops++) {
		int above = int(joint[i].w);
		// The first joint is the character, another one without a parent is a chassis that turns all the way.
		if (above < 0) yaw = i == 0 ? glance * sin(gait.y) : gait.y;
		if (posed[i] > 0) {
			vec3 by = vec3(0.), slide = vec3(0.);
			for (int k = 0; k < channels; k++) {
				float by_ = k == 4 && posed[i] == 2 ? gait.w : channel[k];
				by += turns[i * CHANNELS + k] * by_;
				slide += slides[i * CHANNELS + k] * by_;
			}
			if (above < 0) slide = yawed(slide, gait.y - yaw);	// It lunges to where it heads.
			p = spin(p - joint[i].xyz, by) + joint[i].xyz + slide;
			n = spin(n, by);
		}
		i = above;
	}
	// A foot stays on the board, whatever the body does. A leg with poses of its own is lifted for them.
	float foot = max(0., CUSTOM0.y) * (1. - fall);
	if (posed[at] > 0) foot *= 1. - min(1., act.x + act.y);
	if (foot > 0.) {
		float own = beat + phase[at];
		vec3 step_ = yawed(vec3(0., max(0., cos(own)) * step_height, sin(own) * stride), gait.y - yaw);
		p = mix(p, VERTEX + step_ * pace, foot);
	}
	bool stroke = UV2.y < 9.5;
	vec3 hinge = joint[at].xyz;
	float own = fract((floor(UV2.y + .1) + 1.) * .618);
	if (birth > 0.) {
		if (stroke) {
			// The strokes fly in one after another.
			float away = clamp(birth * 1.5 - own * .5, 0., 1.);
			away *= away;
			p = spin(p - hinge, vec3(0., 0., (own - .5) * 5. * away)) + hinge;
			p += vec3(sin(own * TAU) * 1.7, .5 + cos(own * TAU) * 1.2, 1.4) * away;
		} else p = mix(p, hinge, birth * birth);	// All the rest grows out of its joint.
	}
	if (fall > 0.) {
		// It breaks where it is jointed, and every stroke drops for itself.
		float apart = smoothstep(0., .5, fall);
		vec3 way = vec3(sin(own * TAU), .5 * sin(apart * PI) / max(apart, .01), cos(own * TAU));
		p = spin(p - hinge, vec3(own - .5, .6 - own, fract(own * 7.) - .5) * 1.8 * apart) + hinge + way * vec3(.50, .40, .35) * apart;
	}
	float loose = max(0., -CUSTOM0.y);
	if (loose > 0.) {
		float t = TIME + gait.z;
		vec3 sway = vec3(sin(t * 7.1 + p.y * 5. + p.x * 3.), sin(t * 9.7 + p.x * 7. + p.z * 5.) * .6, cos(t * 6.3 + p.y * 4. + p.z * 3.));
		p += (sway - yawed(vec3(0., 0., 1.2 * pace), gait.y - yaw)) * loose * flutter;
	}
	vec3 board = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[1].xyz);
	p = (MODEL_MATRIX * vec4(yawed(p, yaw), 1.)).xyz;
	p.y = max(p.y, board.y + .02 * size) - smoothstep(.55, 1., fall) * 1.4 * size;
	spot = p;
	float left = 1. - smoothstep(.1, .5, fall);
	state = vec4(act.xyz, left * (1. - .75 * smoothstep(.2, .5, birth)));
	near = 1. - front * (1. - smoothstep(9.6, 12.6, -(VIEW_MATRIX * vec4(board, 1.)).z));
	VERTEX = (VIEW_MATRIX * vec4(p, 1.)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * yawed(n, yaw));
}
