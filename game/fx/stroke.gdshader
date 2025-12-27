shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
// A plate of a broken character: folded lacquer with a glowing end where it snapped. It keeps its place in the character for a
// moment, flies the way of the blow, turns, strikes the board once and burns away from the broken end. Opaque, so many of them stay cheap.
// The lacquer is a cheap cousin of bone/lacquer.gdshaderinc: at this speed nobody sees the studio in it.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

const int LOOKS = 9; // Of bone/paint.gd, in that order.
uniform vec3 face[LOOKS] : source_color;
uniform vec3 candy[LOOKS] : source_color;
uniform vec3 cut[LOOKS] : source_color;
uniform vec3 light[LOOKS] : source_color;
uniform float now;
const float HOLD = 0.035; // Seconds in which the character still stands there and glows.
const float FALL = 19.0;
const float DRAG = 1.9;
varying flat vec3 pure;
varying flat vec3 deep;
varying flat vec3 edge;
varying flat vec3 glowing;
varying flat vec3 info; // Age, share of the life, seed.
varying vec3 facet;
varying vec3 place; // Along the plate from 0 to 1, how far from the break in widths, across.
varying flat float paint;

mat3 spin(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(t.x * axis + vec3(c, axis.z * s, -axis.y * s),
		t.y * axis + vec3(-axis.z * s, c, axis.x * s),
		t.z * axis + vec3(axis.y * s, -axis.x * s, c));
}

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // The look and the direction of the blow, birth, life.
	vec3 spot = MODEL_MATRIX[1].xyz; // The middle in the character and the angle.
	vec3 look = MODEL_MATRIX[2].xyz; // Length, width, seed.
	float age = now - form.y;
	float t = age / form.z;
	info = vec3(age, t, look.z);
	int row = clamp(int(form.x), 0, LOOKS - 1);
	pure = light_of(face[row]);
	deep = light_of(candy[row]);
	edge = light_of(cut[row]);
	glowing = light_of(light[row]);
	vec3 wild = vec3(hash(look.zz * 71.0), hash(look.zz * 37.0 + 5.0), hash(look.zz * 53.0 + 9.0)) * 2.0 - 1.0;
	float course = fract(form.x) * TAU / 0.99;
	vec3 speed = vec3(sin(course), 0.0, cos(course)) * (4.2 + 2.6 * wild.z)
		+ vec3(spot.x * 5.5 + wild.x * 2.0, 3.6 + spot.y * 1.6 + wild.y * 1.6, wild.x * wild.y * 3.0);

	// Through the air, onto the board, up once more, still.
	float gone = max(0.0, age - HOLD);
	vec3 at = MODEL_MATRIX[3].xyz + vec3(spot.xy, 0.0);
	float land = (speed.y + sqrt(speed.y * speed.y + 2.0 * FALL * max(0.0, at.y - 0.05))) / FALL;
	float air = min(gone, land);
	float hop_speed = 0.34 * (FALL * land - speed.y);
	float hop = min(gone - air, 2.0 * hop_speed / FALL);
	float far = (1.0 - exp(-DRAG * air)) / DRAG + 0.45 * exp(-DRAG * land) * (1.0 - exp(-5.0 * (gone - air))) / 5.0;
	at += vec3(speed.x * far, speed.y * air - 0.5 * FALL * air * air + hop_speed * hop - 0.5 * FALL * hop * hop, speed.z * far);
	float rate = 9.0 + 9.0 * abs(wild.y);
	mat3 turn = spin(normalize(wild * vec3(1.0, 0.6, 1.0) + vec3(0.01)), rate * (air + 0.5 * hop)) * spin(vec3(0.0, 0.0, 1.0), spot.z);
	vec3 corner = turn * vec3(VERTEX.x * look.x + UV.x * look.y, VERTEX.yz * look.y) * step(0.0, age) * step(t, 1.0);
	float lying = smoothstep(0.0, 0.12, gone - air); // It comes to rest flat on the board.
	corner.y *= 1.0 - 0.8 * lying;
	at += corner;
	at.y = max(at.y, 0.035);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	facet = normalize(mix(turn * NORMAL, vec3(0.0, 1.0, 0.0), 0.5 * lying));
	place = vec3(VERTEX.x + 0.5, (0.5 - VERTEX.x) * look.x / look.y - UV.x * 0.6, VERTEX.y);
	paint = UV.y;
}

void fragment() {
	float t = clamp(info.y, 0.0, 1.0);
	float grain = noise(vec2(place.y * 3.0 + info.z * 90.0, place.z * 4.0)) * 0.65 + noise(vec2(place.y * 9.0, place.z * 11.0 + info.z * 40.0)) * 0.35;
	float left = (1.0 - place.x) * 0.55 + grain * 0.55 + 0.05 - smoothstep(0.42, 1.0, t) * 1.2; // What the fire has not eaten.
	if (left < 0.0) {
		discard;
	}
	vec3 n = normalize(facet);
	float key = max(0.0, dot(n, vec3(-0.44, 0.67, 0.60)));
	float rim = max(0.0, dot(n, vec3(0.55, 0.54, -0.64)));
	vec3 c;
	if (paint < 0.5) {
		c = mix(deep, pure, smoothstep(0.1, 0.8, key)) * (0.55 + 0.75 * key) + (pure + 0.06) * (0.35 * rim + 1.4 * pow(key, 24.0));
	} else if (paint < 1.5) {
		c = edge * (0.22 + 0.7 * key + 0.4 * rim);
	} else if (paint < 2.5) {
		c = deep * (0.4 + 0.8 * key) + pure * 0.18 * rim;
	} else {
		c = vec3(0.0);
	}
	c = mix(c, c * 0.35, smoothstep(0.35, 0.75, t)); // Soot.
	// The broken end glows and cools, the fire eats on from there.
	float hot = paint > 2.5 ? 1.0 : exp(-max(0.0, place.y) * 5.5) * (0.35 + 0.65 * grain);
	c += glowing * 1.9 * hot * (1.0 - 0.75 * smoothstep(0.1, 0.9, t));
	float burn = (1.0 - smoothstep(0.0, 0.17, left)) * smoothstep(0.38, 0.5, t);
	c += (glowing * 1.5 + EMBER * 0.5) * burn;
	c = mix(c, glowing * 1.3 + pure * 0.5, 1.0 - smoothstep(0.02, 0.09, info.x)); // The blow itself.
	ALBEDO = shown(c);
}
