shader_type spatial;
// One paint for the whole army. blender/xuan/ranks.py says what the vertex channels mean:
// UV2 is the phase of the step and how planted a foot is, the rest is in the included file.
uniform float flash = 0.;
uniform float tempo = 8.5;
uniform float grounded = 0.;	// 1: the origin of the model is the board, even when the body rises above it.
instance uniform float pace = 1.;	// 0: it stands.
// Machines nearer to the lens than the mech glow less, or the front row hides the fight behind it.
// The mech stands 13 m away in the low camera. In the high one nothing comes this close.
uniform float front = .65;
varying vec3 spot;
varying flat float dim;

#include "res://foes/iron.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

void vertex() {
	spot = VERTEX;
	// The body leans towards the camera, the feet stay under it on the board.
	vec3 side = MODEL_MATRIX[0].xyz;
	float size = length(side);
	vec3 ahead = normalize(cross(side, vec3(0, 1, 0))) * size;
	vec3 upright = side * VERTEX.x + vec3(0, size * VERTEX.y - grounded * MODEL_MATRIX[3].y, 0) + ahead * VERTEX.z;
	VERTEX = mix(VERTEX, upright * mat3(MODEL_MATRIX) / (size * size), UV2.y);
	float beat = TIME * tempo + NODE_POSITION_WORLD.x * 1.7 + NODE_POSITION_WORLD.z * 2.3 + UV2.x;
	VERTEX.z += sin(beat) * .15 * UV2.y * pace;
	VERTEX.y += max(0., cos(beat)) * .12 * UV2.y * pace;
	dim = 1. - front * (1. - smoothstep(9.6, 12.6, -(VIEW_MATRIX * vec4(NODE_POSITION_WORLD, 1.)).z));
}

void fragment() {
	Iron m = iron(spot, COLOR.rgb, UV, dot(NORMAL, VIEW));
	ALBEDO = m.albedo * dim;
	METALLIC = m.metallic;
	ROUGHNESS = m.roughness;
	SPECULAR = .5 * dim;
	EMISSION = m.light * dim + flash * (vec3(1., .30, .12) * .55 + m.albedo * .8);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
