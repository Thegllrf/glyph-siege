// The vertex stage of a single machine: what lies below a knee is bent here, everything else moves as a node.
// No `instance uniform`: a browser has room for 64 things that use them, see foes/crowd.gd. What glows by itself
// has a material of its own, or is one of a MultiMesh with custom data.
uniform vec4 knees[12];	// Where each knee is (y, z), and how far it bends. giant/plating.gd numbers them in COLOR.a.
uniform vec4 own_act = vec4(0.);	// How far it winds up, strikes and is hurt: its light flares.

void vertex() {
	if (COLOR.a < .5) {
		vec4 knee = knees[min(int(COLOR.a * 32. + .5), 11)];
		float c = cos(knee.z), s = sin(knee.z);
		mat2 bend = mat2(vec2(c, s), vec2(-s, c));
		VERTEX.yz = bend * (VERTEX.yz - knee.xy) + knee.xy;
		NORMAL.yz = bend * NORMAL.yz;
	}
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	state = vec4(own_act.xyz + INSTANCE_CUSTOM.xyz, 1.);
	near = 1.;
}
