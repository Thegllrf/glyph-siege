shader_type spatial;
stencil_mode write, 2;
// A guest has materials of its own, so it takes no place among the instance variables: a browser has room for 64 things.
#define instance
#include "res://bone/lacquer.gdshaderinc"
