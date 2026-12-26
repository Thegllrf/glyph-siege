shader_type spatial;
// 卒 in obsidian, jade and gold. The vertex channels are those of the army, see blender/xuan/ranks.py:
// COLOR paint with its shadow, UV metallic and glow, UV2 phase of the step and how planted a foot is.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OWN uniform	// See foes/crowd.gd.
#else
#define OWN instance uniform
#endif
OWN float beat = 0.;	// Grows with the way it runs.
OWN float pace = 0.;	// 0: it stands.
OWN float heat = 0.;	// 1: it has just shot.

#include "res://scene/renderer.gdshaderinc"

void vertex() {
	// The body leans towards the camera, the feet stay under it on the board.
	vec3 side = MODEL_MATRIX[0].xyz;
	float size = max(length(side), .001);
	vec3 ahead = normalize(cross(side, vec3(0, 1, 0))) * size;
	vec3 upright = side * VERTEX.x + vec3(0, size * VERTEX.y - MODEL_MATRIX[3].y, 0) + ahead * VERTEX.z;
	VERTEX = mix(VERTEX, upright * mat3(MODEL_MATRIX) / (size * size), UV2.y);
	VERTEX.z += sin(beat + UV2.x) * .17 * UV2.y * pace;
	VERTEX.y += max(0., cos(beat + UV2.x)) * .13 * UV2.y * pace;
}

void fragment() {
	float lamp = step(.5, UV.y);
	// Obsidian would vanish on the dark board: its outline catches the jade light.
	vec3 rim = vec3(.02, .20, .16) * pow(1. - max(0., dot(NORMAL, VIEW)), 3.) * step(.5, UV.x);
	ALBEDO = shown(COLOR.rgb * mix(1., .3, lamp) + rim * .4);
	METALLIC = UV.x * (1. - lamp);
	ROUGHNESS = .36;
	EMISSION = shown(COLOR.rgb * UV.y * (1. + lamp * (.6 + 1.6 * heat)) + rim * .5);
}
