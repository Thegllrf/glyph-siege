shader_type spatial;
// One paint for the whole army. blender/xuan/ranks.py says what the vertex channels mean:
// COLOR paint with its shadow, UV metallic and glow, UV2 phase of the step and how planted a foot is.
uniform float flash = 0.;
uniform float tempo = 8.5;
uniform float grounded = 0.;	// 1: the origin of the model is the board, even when the body rises above it.
instance uniform float pace = 1.;	// 0: it stands.
varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * vec3(.1031, .1030, .0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float grain(vec3 p) {
	vec3 a = floor(p), w = smoothstep(vec3(0), vec3(1), fract(p));
	vec2 o = vec2(0, 1);
	return mix(mix(mix(hash(a), hash(a + o.yxx), w.x), mix(hash(a + o.xyx), hash(a + o.yyx), w.x), w.y),
		mix(mix(hash(a + o.xxy), hash(a + o.yxy), w.x), mix(hash(a + o.xyy), hash(a + o.yyy), w.x), w.y), w.z);
}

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
}

void fragment() {
	float wear = grain(spot * 7.) * .6 + grain(spot * 31.) * .4;
	float lamp = step(.5, UV.y);
	float enamel = step(UV.x, .3) * (1. - lamp);
	float chip = enamel * smoothstep(.64, .68, wear);
	vec3 paint = mix(COLOR.rgb * mix(.55, 1.25, wear), vec3(.03, .022, .02), chip * .9);
	float rim = pow(1. - max(0., dot(NORMAL, VIEW)), 3.);
	// Dark iron would vanish on a dark board: its outline catches the fire.
	vec3 warm = vec3(.42, .15, .06) * rim * (1. - enamel) * (1. - lamp);
	ALBEDO = mix(paint + warm * .4, COLOR.rgb * .3, lamp);
	METALLIC = mix(UV.x, .6, chip) * (1. - lamp);
	ROUGHNESS = mix(.30, .62, wear);
	EMISSION = COLOR.rgb * UV.y * (lamp * 1.7 + (1. - lamp) * (1. - chip)) + warm * .5;
	EMISSION += flash * (vec3(1., .30, .12) * .55 + ALBEDO * .8);
}
