shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Low curtain of qi on the rim. It shoots up when the core grows.
#include "res://scene/renderer.gdshaderinc"

uniform vec3 tint : source_color;
uniform float elapsed;
uniform float wound;
uniform float power;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float h = clamp(at.y+.5,0.,1.);
	float a = atan(at.z,at.x);
	float flow = .62+.22*sin(a*9.+elapsed*1.1)+.16*sin(a*23.-elapsed*1.7);
	float flicker = 1.-wound*.6*(.5+.5*sin(elapsed*7.));
	vec3 glow = mix(light_of(tint),vec3(1.,.17,.035),min(1.,wound*2.));
	ALBEDO = glow*pow(1.-h,2.2)*flow*flicker*power;
	ALBEDO = added(ALBEDO, 1.0);
}
