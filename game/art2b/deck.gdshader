shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define RIM_SHARE .16
#include "res://scene/stone_light.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"
// The chessboard as a proving ground: cast slabs, painted lines that tracks have worn, oil and rain in the hollows.
// Lighter than the machines' shadows and darker than their paint, so that both stand out.
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D tile : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 waves[3];
uniform float clock;
varying vec2 pos;
const vec3 JADE = vec3(.047, .913, .686);

void vertex() { pos = (MODEL_MATRIX * vec4(VERTEX, 1.)).xz; }

float stripe(float d, float r) {
	float aa = max(.002, fwidth(d) * .8);
	return 1. - smoothstep(r - aa, r + aa, abs(d));
}
float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031, .1030, .0973));
	k += dot(k, k.yzx + 33.33);
	return fract((k.x + k.y) * k.z);
}

void fragment() {
	vec2 p = pos;
	vec2 cell = vec2(3.5, 28. / 9.);
	vec2 uv = p / cell + vec2(0, .5);
	vec2 id = floor(uv);
	vec2 side = (fract(uv) - .5) * cell;
	vec2 m = cell * .5 - abs(side);
	float border = max(abs(p.x), abs(p.y));
	float inside = step(border, 14.04);
	float r = length(p);
	float river = step(abs(p.y), cell.y * .5) * inside;
	float gate = 1. - river * step(abs(p.x), 13.92);
	float line = min(m.y, mix(9., m.x, gate));

	vec4 wide = texture(tile, p * .045 + .3);
	vec4 mid = texture(tile, p * .19);
	vec4 fine = texture(tile, p.yx * .83);
	float roll = hash(id + 2.5);

	// Slabs: every cell is four plates cast at different times.
	vec2 q = abs(fract(uv * vec2(2., 2.)) - .5);
	vec2 joint = (.5 - q) * cell * .5;
	float seam = 1. - smoothstep(.012, .030, min(joint.x, joint.y));
	float cast = hash(floor(uv * 2.) + 7.);
	vec3 slab = mix(vec3(.034, .050, .062), vec3(.062, .080, .092), wide.r * .45 + mid.r * .20 + cast * .35);
	slab *= mix(.94, 1.04, fine.r);
	slab *= mix(1., .62, smoothstep(.80, .97, mid.g * .6 + wide.r * .4));	// Pits.
	float oil = smoothstep(.66, .86, texture(tile, p * .061 + .63).r * .8 + mid.r * .2);
	slab *= mix(1., .72, oil);
	slab *= mix(1.18, .80, smoothstep(3., 16., r));
	// Tracks drag dust along the files.
	slab = mix(slab, vec3(.100, .092, .078), .22 * smoothstep(.55, .95, texture(tile, p.yx * vec2(.02, .33)).a) * (1. - oil));

	// The river: a lower bed of steel plates between two striped kerbs.
	vec2 rib = abs(fract(p * vec2(.5, 1.6)) - .5);
	vec3 bed = vec3(.040, .062, .066) * mix(.7, 1.25, mid.r) * mix(1., .55, smoothstep(.46, .49, max(rib.x, rib.y * .96)));
	slab = mix(slab, bed, river);
	seam *= 1. - river;

	// Paint: chess lines, dial, palace. It is gone where the wheels run.
	float worn = smoothstep(.62, .40, mid.g * .55 + wide.r * .30 + fine.g * .22);
	float lines = stripe(line, .040);
	float palace = stripe((abs(p.x) / cell.x - abs(abs(p.y) / cell.y - 3.5)) * 2.32, .034) * step(abs(p.x), 3.54) * step(7.72, abs(p.y));
	vec2 mark = abs(floor(uv + .5) - vec2(0, .5));
	float soldier = (1. - step(.1, abs(mark.y - 1.5))) * (1. - mod(mark.x, 2.));
	float cannon = (1. - step(.1, abs(mark.y - 2.5))) * (1. - step(.1, abs(mark.x - 3.)));
	float station = stripe(min(m.x, m.y) - .26, .026) * step(max(m.x, m.y), .66) * max(soldier, cannon) * gate;
	float angle = atan(p.y, p.x + .001);
	float dial = stripe(r - 3.05, .030) + stripe(r - 3.26, .09) * stripe(sin(36. * angle), .16);
	float white = clamp(max(max(lines, palace), station) + dial, 0., 1.) * inside * mix(.25, .95, worn);
	slab = mix(slab, vec3(.40, .37, .30), white * .62);
	float kerb = stripe(abs(p.y) - 1.52, .115) * inside;
	float bars = smoothstep(.45, .55, abs(fract((p.x + p.y) * 1.6) - .5) * 2.);
	slab = mix(slab, mix(vec3(.018), vec3(.46, .25, .035), bars), kerb * mix(.35, 1., worn) * .85);
	float rim = stripe(border - 14.22, .16);
	slab = mix(slab, mix(vec3(.018), vec3(.46, .25, .035), bars), rim * mix(.3, 1., worn) * .8);

	// Rain stands in the hollows and shows the sky.
	float hollow = texture(tile, p * .052 + .17).r * .75 + mid.r * .25 + seam * .10;
	float wet = smoothstep(.70, .78, hollow) * (1. - .7 * river);
	float damp = smoothstep(.52, .70, hollow);
	slab *= mix(1., .74, damp);
	slab *= mix(1., .55, seam);

	ALBEDO = shown(slab);
	ROUGHNESS = mix(mix(.86, .55, damp), .07, wet);
	METALLIC = river * .4 * (1. - wet);
	SPECULAR = .5;
	AO = mix(1., .5, seam);
	NORMAL = normalize(NORMAL + vec3(fine.g - .5, fine.r - .5, 0.) * .10 * (1. - wet));
	vec3 glow = vec3(0.);
	for (int i = 0; i < 3; i++) {
		if (waves[i].w < 3.) {
			float behind = waves[i].w * 11. - r;
			glow += waves[i].rgb * smoothstep(-.35, .10, behind) * exp(-max(0., behind) * 1.1) * (1. - smoothstep(1.2, 2.3, waves[i].w)) * (seam * .8 + .02);
		}
	}
	EMISSION = shown(glow);
}
