shader_type spatial;
stencil_mode write, 2;
// A rare guest: every body has materials of its own, so it takes no place among the instance variables. A browser
// has room for 64 things there.
#include "res://bone/lacquer.gdshaderinc"

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	state = vec4(0., 0., 0., 1.);
	near = 1.;
}
