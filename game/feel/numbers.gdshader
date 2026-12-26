shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the mech of the player, see core/arena.gd.
// One instance is one number. As in fx/stage.gd its transform holds no transform:
// height, birth, life / value, look, side / colour in linear light / place.
#include "res://scene/renderer.gdshaderinc"

uniform float now;
uniform vec3 hero; // The middle of the player's mech. Numbers move aside for it.
uniform sampler2D digits : filter_linear, repeat_disable; // 0 to 9, minus, plus. 0.5 is the edge.
varying flat vec3 tint;
varying flat vec3 info; // value, number of signs, 1 with a minus
varying flat float fade;
varying vec2 at;

const vec2 ROOM = vec2(1.75, 2.1); // Metres beside and above the middle of the mech that stay free.
const float RISE = 0.75;
const float FAR = 23.0; // Distance at which a number has its nominal size.

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz;
	vec3 look = MODEL_MATRIX[1].xyz;
	tint = MODEL_MATRIX[2].xyz;
	float t = (now - form.y) / form.z;
	float minus = step(1.5, look.y);
	info = vec3(look.x, (look.x < 9.5 ? 1.0 : look.x < 99.5 ? 2.0 : look.x < 999.5 ? 3.0 : 4.0) + minus, minus);
	fade = step(0.0, t) * (1.0 - smoothstep(0.6, 1.0, t)) * mix(0.8, 1.0, step(0.5, look.y));
	vec3 place = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + vec3(0.0, RISE * (1.0 - (1.0 - t) * (1.0 - t)), 0.0), 1.0)).xyz;
	vec3 middle = (VIEW_MATRIX * vec4(hero, 1.0)).xyz;
	float high = form.x * mix(1.0, -place.z / FAR, 0.75) * mix(1.45, 1.0, smoothstep(0.0, 0.16, t));
	vec2 half_size = vec2(info.y * 0.62, 1.0) * high * 0.5;
	// Where it would lie on the mech, seen from the camera.
	float scale = middle.z / place.z;
	vec2 off = place.xy * scale - middle.xy;
	vec2 room = ROOM + half_size * scale;
	float level = 1.0 - smoothstep(room.y - 0.5, room.y, abs(off.y));
	float side = abs(off.x) > 0.05 ? sign(off.x) : (look.z < 0.5 ? -1.0 : 1.0);
	float over = max(0.0, room.x - abs(off.x)) * level;
	if (look.y < 0.5) {
		fade *= 1.0 - smoothstep(0.0, 0.5, over); // Too many to find another place for them.
	} else {
		place.x += side * over * mix(1.0, 1.3, look.z) / scale; // Not all to one line.
	}
	at = VERTEX.xy + 0.5;
	place.xy += VERTEX.xy * 2.0 * half_size;
	POSITION = fade > 0.0 ? PROJECTION_MATRIX * vec4(place, 1.0) : vec4(0.0, 0.0, 2.0, 0.0);
}

void fragment() {
	float x = at.x * info.y;
	int cell = int(x);
	int sign_at = 10;
	int digit = sign_at;
	if (info.z < 0.5 || cell > 0) {
		int power = int(info.y) - 1 - cell;
		int value = int(info.x + 0.5);
		for (int i = 0; i < power; i++) {
			value /= 10;
		}
		digit = value % 10;
	}
	// A sign is 0.62 of its height wide and the cell 0.75.
	vec2 uv = vec2((float(digit) + 0.5 + (fract(x) - 0.5) * 0.827) / 12.0, 1.0 - at.y);
	float depth = textureLod(digits, uv, 0.0).r;
	float soft = clamp(fwidth(at.y) * 64.0 / 18.0, 0.02, 0.2);
	float inside = smoothstep(0.5 - soft, 0.5 + soft, depth);
	ALBEDO = mix(vec3(0.004, 0.002, 0.001), tint, inside); // Both in linear light.
	ALPHA = cover(ALBEDO, smoothstep(0.24 - soft, 0.24 + soft, depth) * fade);
	ALBEDO = shown(ALBEDO);
}
