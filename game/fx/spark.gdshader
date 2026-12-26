shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// One instance is a whole spray. VERTEX.z is the number of the spark, which decides its way.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
varying vec3 tone;
varying vec3 face; // along, across, light

const vec3 GRAVITY = vec3(0.0, -13.0, 0.0);
const float DRAG = 5.0;

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // speed, birth, life
	vec4 hue = hue_of(form);
	vec3 look = MODEL_MATRIX[1].xyz; // number of sparks, colour, seed
	vec3 aim = MODEL_MATRIX[2].xyz; // direction, its length is the focus
	float age = now - form.y;
	vec2 key = vec2(VERTEX.z * 7.13 + 1.0, look.z * 91.7);
	vec3 wild = vec3(hash(key), hash(key + 3.1), hash(key + 7.7)) * 2.0 - 1.0;
	float luck = hash(key + 13.9);
	float t = age / (form.z * (0.55 + 0.45 * luck));
	float alive = step(VERTEX.z, look.x - 0.5) * step(0.0, age) * step(t, 1.0);
	vec3 way = normalize(aim + wild + vec3(0.0, 0.55, 0.0));
	float push = form.x * (0.45 + 0.75 * luck);
	float slow = exp(-DRAG * age);
	vec3 at = MODEL_MATRIX[3].xyz + way * push * (1.0 - slow) / DRAG + 0.5 * GRAVITY * age * age;
	vec3 speed = way * push * slow + GRAVITY * age;
	at.y = max(at.y, 0.05);
	vec3 along = normalize(speed);
	vec3 side = cross(along, CAMERA_POSITION_WORLD - at);
	side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
	float size = (0.030 + 0.030 * hash(key + 21.0)) * alive * (look.x > 11.5 ? 1.9 : 1.0);
	at += along * VERTEX.x * (0.10 + length(speed) * 0.045) * alive + side * VERTEX.y * size * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	tone = look.y < 0.5 ? JADE * 1.2 : (look.y < 1.5 ? GOLD : mix(EMBER * 1.2, JADE * 1.1, step(0.8, luck)));
	tone = dye(tone, hue);
	face = vec3(VERTEX.xy * 2.0, clamp(t, 0.0, 1.0));
}

void fragment() {
	float d = abs(face.y) / max(0.001, 0.5 + 0.5 * face.x); // Pointed at the back.
	vec3 c = mix(tone + PALE * exp(-d * d * 5.0) * (1.0 - face.z), tone * 0.55, face.z);
	float mask = (1.0 - smoothstep(0.6, 1.0, d)) * (1.0 - smoothstep(0.6, 1.0, face.z)) * (1.0 - smoothstep(0.8, 1.0, face.x));
	ALBEDO = c * mask;
	ALPHA = mask * 0.6;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
