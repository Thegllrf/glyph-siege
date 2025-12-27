shader_type spatial;
render_mode skip_vertex_transform;
// 拼装模型: the small enemies. blender/art2-a says what the channels mean: COLOR is light, how much of the element's
// colour, and whether it is a stroke; UV2 is the joint and how firmly it stands on the board.
uniform sampler2D colour : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D orm : filter_linear_mipmap_anisotropic;
uniform vec3 element : source_color = vec3(.85, .20, .11);
uniform float swap = 0.;	// 1: painted in the colour of an element.
uniform float ground = .92;
uniform float tempo = 9.;
uniform int show = 0;	// 1 only the strokes, 2 only the rest, for the check pictures.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform sampler2D crowd : filter_nearest;
uniform int slot = 0;
#else
instance uniform vec4 own_act = vec4(0.);
instance uniform vec3 own_gait = vec3(1., 0., 0.);
#endif
varying flat float hurt;
varying flat float ash;
varying flat float lit;
varying flat float hide;
#include "res://scene/renderer.gdshaderinc"

vec3 about(vec3 p, vec3 at, float a) {	// Around the X axis.
	p -= at;
	return at + vec3(p.x, p.y * cos(a) - p.z * sin(a), p.z * cos(a) + p.y * sin(a));
}

void vertex() {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 act = texelFetch(crowd, ivec2(0, slot), 0);
	vec3 gait = texelFetch(crowd, ivec2(1, slot), 0).xyz;
#else
	vec4 act = own_act;
	vec3 gait = own_gait;
#endif
	float fall = max(act.w, 0.);
	float birth = max(-act.w, 0.);
	float beat = TIME * tempo + gait.z * 7.;
	float pace = gait.x * (1. - fall) * (1. - birth);
	int joint = int(UV2.x + .5);
	vec3 p = VERTEX;
	vec3 n = NORMAL;
	float lean = .10 * pace - act.x * .28 + act.y * .42 + act.z * -.12 + sin(TIME * 2.1 + gait.z * 5.) * .02;
	float swing = 0.;
	vec3 hinge = vec3(0.);
	if (joint == 1) { swing = sin(beat) * .42 * pace; hinge = vec3(0., .42, .02); }
	else if (joint == 2) { swing = -sin(beat) * .55 * pace; hinge = vec3(0., -.02, .0); }
	else if (joint == 3) { swing = act.x * -.9 + act.y * .5 + sin(beat * 2.) * .10 * pace; hinge = vec3(0., .10, .14); }
	p = about(p, hinge, swing);
	n = about(n, vec3(0.), swing);
	float up = abs(sin(beat)) * .09 * pace;
	if (joint == 1 || joint == 2) p.y += max(0., cos(beat) * (joint == 1 ? 1. : -1.)) * .14 * pace * UV2.y;
	float body = joint == 1 || joint == 2 ? .35 : 1.;
	p = about(p, vec3(0., -.3, 0.), lean * body);
	n = about(n, vec3(0.), lean * body);
	p.y += up * body;
	p.x += sin(beat) * .05 * pace * body;
	// Struck down: it goes over backwards and sinks into the board.
	float over = -1.45 * smoothstep(0., .55, fall);
	p.y += ground;
	p = about(p, vec3(0., .1, -.2), over);
	n = about(n, vec3(0.), over);
	p *= 1. - birth * birth;
	float yaw = .55 * sin(gait.y);
	p = vec3(p.x * cos(yaw) + p.z * sin(yaw), p.y, p.z * cos(yaw) - p.x * sin(yaw));
	n = vec3(n.x * cos(yaw) + n.z * sin(yaw), n.y, n.z * cos(yaw) - n.x * sin(yaw));
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 board = MODEL_MATRIX[3].xyz - vec3(0., ground * size, 0.);
	vec3 at = board + mat3(MODEL_MATRIX) * p - vec3(0., smoothstep(.55, 1., fall) * .9 * size, 0.);
	hurt = act.z;
	ash = smoothstep(.1, .5, fall);
	lit = (1. + act.x * 1.6) * (1. - ash);
	hide = show == 0 ? 0. : (show == 1 ? 1. - COLOR.b : COLOR.b);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * n);
}

void fragment() {
	if (hide > .5) discard;
	vec3 paint = light_of(texture(colour, UV).rgb);
	vec3 finish = texture(orm, UV).rgb;
	float bright = dot(paint, vec3(.3, .5, .2));
	paint = mix(paint, light_of(element) * bright / .165, swap * COLOR.g);
	paint = mix(paint, vec3(bright) * .7, ash);
	ALBEDO = shown(paint);
	AO = finish.r;
	AO_LIGHT_AFFECT = .35;
	ROUGHNESS = finish.g;
	METALLIC = finish.b;
	EMISSION = shown(paint * COLOR.r * 1.3 * lit + hurt * (vec3(1., .8, .6) * .10 + paint * .8));
}
