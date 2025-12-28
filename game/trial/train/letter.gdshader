shader_type spatial;
// The characters of 一字长蛇. COLOR: lacquer and how much of it shines by itself. UV: the axle of a wheel, or 0.
// INSTANCE_CUSTOM: glow, white flash, how much of the colour is left, how far the wheels have rolled, or -1000: seen in front of all others.
#include "res://scene/renderer.gdshaderinc"
varying flat vec4 own;

void vertex() {
	own = INSTANCE_CUSTOM;
	bool over = own.w < -500.; // Not on wheels: it is to be seen in any crowd.
	if (UV.y > .01 && !over) {
		vec2 axle = vec2(UV.x, UV.y - 1.);
		vec2 off = VERTEX.yz - axle;
		float c = cos(own.w), s = sin(own.w);
		VERTEX.yz = axle + vec2(off.x * c - off.y * s, off.x * s + off.y * c);
		NORMAL.yz = vec2(NORMAL.y * c - NORMAL.z * s, NORMAL.y * s + NORMAL.z * c);
	}
	if (over && !IN_SHADOW_PASS) {
		// The same place in the picture, but in front of everything that stands on the board.
		vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.)).xyz;
		VERTEX = mix(eye, VERTEX, .3);
	}
}

void fragment() {
	vec3 paint = pow(COLOR.rgb, vec3(2.2)); // No renderer decodes the colour of a vertex.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	paint = pow(paint, vec3(1.35)) * .75; // It adds up the lamps in sRGB, and every lacquer turns pale.
#endif
	paint = mix(vec3(dot(paint, vec3(.3, .5, .2))) * .5, paint, own.z);
	float edge = pow(1. - clamp(dot(NORMAL, VIEW), 0., 1.), 3.);
	ALBEDO = shown(paint * .8);
	ROUGHNESS = .5;
	SPECULAR = .3;
	// A little light of its own: it has to be read at night too.
	EMISSION = shown(paint * (COLOR.a * (.42 + 1.8 * own.x) + .04 + edge * .3) + vec3(own.y));
}
