// The vertex stage of a single machine: what lies below a knee is bent here, everything else moves as a node.
instance uniform vec4 own_knee = vec4(0.);	// Where the knee is (y, z), and how far it bends.
instance uniform vec4 own_act = vec4(0.);	// How far it winds up, strikes and is hurt: its light flares.

void vertex() {
	if (COLOR.a < .5) {
		float c = cos(own_knee.z), s = sin(own_knee.z);
		mat2 bend = mat2(vec2(c, s), vec2(-s, c));
		VERTEX.yz = bend * (VERTEX.yz - own_knee.xy) + own_knee.xy;
		NORMAL.yz = bend * NORMAL.yz;
	}
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	state = vec4(own_act.xyz, 1.);
	near = 1.;
}
