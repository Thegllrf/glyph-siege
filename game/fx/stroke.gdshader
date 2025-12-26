shader_type spatial;
render_mode unshaded, cull_back, fog_disabled, shadows_disabled;
// One stroke of a broken character. It keeps its place in the glyph for a moment, flies off,
// turns and burns away from the edges. Opaque, so many of them stay cheap.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float now;
varying flat vec3 metal;
varying flat vec2 info; // share of the life, seed
varying vec3 facet;
varying vec3 place;
varying float front;

mat3 spin(vec3 axis, float angle) {
	float s = sin(angle);
	float c = cos(angle);
	vec3 t = axis * (1.0 - c);
	return mat3(t.x * axis + vec3(c, axis.z * s, -axis.y * s),
		t.y * axis + vec3(-axis.z * s, c, axis.x * s),
		t.z * axis + vec3(axis.y * s, -axis.x * s, c));
}

void vertex() {
	vec3 form = MODEL_MATRIX[0].xyz; // packed colour, birth, life
	vec3 spot = MODEL_MATRIX[1].xyz; // centre in the glyph and angle
	vec3 look = MODEL_MATRIX[2].xyz; // length, width, seed
	float age = now - form.y;
	float t = age / form.z;
	info = vec2(t, look.z);
	metal = vec3(floor(form.x / 65536.0), mod(floor(form.x / 256.0), 256.0), mod(form.x, 256.0)) / 255.0;
	metal *= metal;
	// The glyph faces the camera with the same tilt as the enemies.
	mat3 facing = mat3(INV_VIEW_MATRIX[0].xyz, vec3(0.0), vec3(0.0));
	facing[2] = normalize(mix(vec3(0.0, 0.0, 1.0), INV_VIEW_MATRIX[2].xyz, 0.75));
	facing[1] = cross(facing[2], facing[0]);
	vec3 wild = vec3(hash(look.zz * 71.0), hash(look.zz * 37.0 + 5.0), hash(look.zz * 53.0 + 9.0)) * 2.0 - 1.0;
	mat3 turn = facing * spin(normalize(wild + vec3(0.01)), age * age * (9.0 + 14.0 * abs(wild.y)))
		* spin(vec3(0.0, 0.0, 1.0), spot.z);
	vec3 corner = VERTEX * vec3(look.x, look.y, look.y) * step(0.0, age) * step(t, 1.0);
	vec3 way = facing * vec3(spot.xy * 6.5 + wild.xy * 2.2, wild.z * 3.0) + vec3(0.0, 3.2, 0.0);
	float gone = max(0.0, age - 0.015);
	vec3 at = MODEL_MATRIX[3].xyz + facing * vec3(spot.xy, 0.0) + turn * corner;
	at += way * (1.0 - exp(-5.0 * gone)) * 0.42 - vec3(0.0, 4.6, 0.0) * gone * gone;
	at.y = max(at.y, 0.04);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
	facet = turn * NORMAL;
	place = VERTEX;
	front = NORMAL.z;
}

void fragment() {
	float t = clamp(info.x, 0.0, 1.0);
	float grain = noise(vec2(place.x * 7.0 + info.y * 90.0, place.y * 3.0 + place.z * 4.0)) * 0.7
		+ noise(vec2(place.x * 21.0, place.y * 8.0 + info.y * 40.0)) * 0.3;
	float inner = min(1.0 - abs(place.x) * 2.0, 1.0) * 0.55;
	float left = grain * 0.65 + inner - smoothstep(0.12, 1.0, t) * 1.25;
	if (left < 0.0) {
		discard;
	}
	vec3 n = normalize(facet);
	float key = max(0.0, dot(n, vec3(-0.44, 0.67, 0.60)));
	float rim = max(0.0, dot(n, vec3(0.55, 0.54, -0.64)));
	// Coloured enamel on the front, dark iron on the bevels and behind.
	vec3 body = mix(vec3(0.018, 0.021, 0.026), metal, smoothstep(0.86, 0.95, front));
	vec3 c = body * (0.25 + 0.95 * key) + vec3(0.05, 0.10, 0.10) * rim + vec3(0.30, 0.26, 0.20) * pow(key, 14.0);
	c = mix(c, c * 0.30, smoothstep(0.10, 0.6, t));
	float burn = 1.0 - smoothstep(0.0, 0.16, left);
	c += (EMBER * 1.7 + GOLD * 0.35 * burn * burn) * burn * smoothstep(0.02, 0.12, t);
	c += (metal + PALE * 0.22) * (1.0 - smoothstep(0.0, 0.10, t)) * smoothstep(0.35, 0.75, grain + 0.2); // The blow itself.
	ALBEDO = c;
	ALBEDO = shown(ALBEDO);
}
