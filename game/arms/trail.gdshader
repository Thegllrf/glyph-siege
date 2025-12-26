shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
stencil_mode read, compare_not_equal, 1; // Never over the character of the player, see core/arena.gd.
// The air behind the crescents: a brush stroke along their circle that dries out before the next blade.
#include "res://scene/renderer.gdshaderinc"
#include "res://fx/common.gdshaderinc"

uniform float heading;
uniform float blades = 1.;
uniform float wide = .15; // Of the stroke, in radii.
uniform int element = 0; // 1 to 5 of the 五行.
varying vec2 face;

void vertex() {
	face = VERTEX.xz;
}

void fragment() {
	float r = length(face);
	float around = 6.28318 / blades;
	float behind = mod(heading - atan(face.x, face.y), around) / min(around, 2.3); // 0 at the blade
	float hair = noise(vec2(r * 34., (heading - behind) * 1.5)) * .6 + noise(vec2(r * 80., behind * 5.)) * .4;
	float across = (r - 1.) / wide;
	float body = (1. - smoothstep(.35, 1., abs(across))) * smoothstep(behind * 1.1 - .25, behind * 1.1 + .1, hair);
	float edge = line(across - .55, .22) * (1. - smoothstep(0., .8, behind));
	float fade = pow(max(0., 1. - behind), 1.6);
	vec4 c = glow(JADE * .55 * body + (JADE + PALE * .5) * edge * .8, fade);
	ALBEDO = dye(c.rgb, element == 0 ? vec4(0.) : vec4(HUES[max(0, element - 1)], 1.));
	ALPHA = c.a;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
