shader_type spatial;
stencil_mode write, 2;
// 卒 in the lacquer of docs/BONE.md. blender/bone/pawn.py: UV2.y is 12 for the left foot, 13 for the right one.
#include "res://bone/lacquer.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define OWN uniform	// See foes/crowd.gd.
#else
#define OWN instance uniform
#endif
OWN float beat = 0.;	// Grows with the way it runs.
OWN float pace = 0.;	// 0: it stands.
OWN float fired = 0.;	// 1: it has just shot.
const float HIP = .46;

void vertex() {
	if (UV2.y > 11.5) {
		// Two feet run below a body that stays upright, whatever the view does with it.
		float own = beat + (UV2.y > 12.5 ? PI : 0.);
		float planted = clamp((HIP - VERTEX.y) / HIP, 0., 1.);
		VERTEX.z += sin(own) * .16 * planted * pace;
		VERTEX.y += max(0., cos(own)) * .12 * planted * pace;
	}
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	state = vec4(0., fired, 0., 1.);
	near = 1.;
}
