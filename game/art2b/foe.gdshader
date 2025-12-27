shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, skip_vertex_transform;
// The army of rust: the paint of machine.gdshader and the gait of a wreck. UV2.x is the limb: 0 the skull, 1 the leg,
// 2 the pile it leans on, 3 the jaw. foes/trooper.gd tells what the machine is doing.
#include "res://scene/renderer.gdshaderinc"
#include "res://art2b/paint.gdshaderinc"
uniform float ground = .92;
uniform float size_of = .40;	// Metres per unit of the drawing.
uniform float tempo = 6.5;
uniform sampler2D crowd : filter_nearest;
uniform int slot = 0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
instance uniform vec4 own_act = vec4(0.);
instance uniform vec3 own_gait = vec3(1., 0., 0.);
#endif
varying flat float dim;
varying flat float glow;
varying flat float hurt;

vec3 spin_x(vec3 p, float a) { return vec3(p.x, p.y * cos(a) - p.z * sin(a), p.y * sin(a) + p.z * cos(a)); }
vec3 spin_z(vec3 p, float a) { return vec3(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a), p.z); }
vec3 yawed(vec3 p, float a) { return vec3(p.x * cos(a) + p.z * sin(a), p.y, p.z * cos(a) - p.x * sin(a)); }

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 act = texelFetch(crowd, ivec2(0, slot), 0);
	vec3 gait = texelFetch(crowd, ivec2(1, slot), 0).xyz;
#else
	vec4 act = own_act;
	vec3 gait = own_gait;
#endif
	extra = UV2.y;
	spot = VERTEX;
	face = NORMAL;
	hurt = act.z;
	float fall = max(act.w, 0.), birth = max(-act.w, 0.);
	float pace = gait.x * (1. - fall) * (1. - birth);
	float beat = TIME * tempo + gait.z;
	int limb = int(UV2.x + .5);
	vec3 p = VERTEX + vec3(0., ground, 0.);		// from the board up
	vec3 n = NORMAL;
	float step_ = sin(beat);
	if (limb == 1) {
		vec3 hip = vec3(-1.44, 3.9, .1) * size_of;
		float a = .30 * step_ * pace;
		p = spin_x(p - hip, a) + hip + vec3(0., .10 * max(0., cos(beat)) * pace, 0.);
		n = spin_x(n, a);
	} else {
		if (limb == 2) {
			vec3 hip = vec3(1.95, 2.35, 0.) * size_of;
			float a = -.35 * step_ * pace - 1.1 * act.x + 1.5 * act.y;
			p = spin_x(p - hip, a) + hip;
			n = spin_x(n, a);
		} else if (limb == 3) {
			vec3 hinge = vec3(0., 2.5, -.9) * size_of;
			float a = .06 + .05 * sin(beat * 2.) * pace + .34 * act.x - .06 * act.y;
			p = spin_x(p - hinge, a) + hinge;
			n = spin_x(n, a);
		}
		// It heaves itself over the pile and drops onto the leg.
		float roll = -.085 * cos(beat) * pace;
		vec3 foot = vec3(-.5 + 1.4 * step(0., -roll), 0., 0.) * size_of;
		p = spin_z(p - foot, roll) + foot;
		n = spin_z(n, roll);
		p.y += .05 * abs(sin(beat)) * pace;
	}
	float lean = -.10 * act.x + .30 * act.y + .06 * pace;	// It leans into its walk, back for the blow.
	float down = smoothstep(0., .55, fall);
	float tilt = atan(MODEL_MATRIX[1].z, MODEL_MATRIX[1].y) * .55;
	p = spin_x(p, lean + tilt - 1.35 * down * down);
	n = spin_x(n, lean + tilt - 1.35 * down * down);
	p *= mix(1., .05, birth * birth);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 board = MODEL_MATRIX[3].xyz - vec3(0., ground * size, 0.);
	float turn = .38 * sin(gait.y);
	p = board + yawed(p, turn) * size - vec3(0., smoothstep(.6, 1., fall) * 1.6, 0.);
	n = yawed(n, turn);
	high = p.y;
	dim = 1. - .45 * (1. - smoothstep(9.6, 12.6, -(VIEW_MATRIX * vec4(board, 1.)).z));
	glow = (1. + act.x * 1.5) * (1. - down);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * n);
}

void fragment() {
	if (only > 0 && (extra > .5) != (only > 1)) { discard; }
	Metal m = metal(UV, COLOR, clamp(dot(NORMAL, VIEW), 0., 1.));
	NORMAL = raised(NORMAL, VERTEX, m.relief);
	ALBEDO = shown(m.albedo * dim);
	ROUGHNESS = m.rough;
	METALLIC = m.metal;
	AO = m.ao;
	AO_LIGHT_AFFECT = .55;
	EMISSION = shown(m.light * glow * dim + hurt * (vec3(1., .45, .22) * .10 + m.albedo * .8));
}
