shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Light that stands on the ground and always turns to the camera.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color;
uniform vec2 extent = vec2(3.,14.); // Width and height in metres.
uniform float power;
uniform float slim = 1.; // Its width shrinks to a thread.
uniform float flow; // How far the streaks have run up.

void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
	VERTEX = side*VERTEX.x*extent.x+vec3(0.,(VERTEX.y+.5)*extent.y,0.);
}

void fragment() {
	float x = abs(UV.x*2.-1.)/max(slim,.02);
	float up = 1.-UV.y;
	float streak = texture(grain,vec2(UV.x*.9,up*.35-flow)).r*.6+texture(grain,vec2(UV.x*2.3,up*.6-flow*1.7)).g*.4;
	float edge = 1.-smoothstep(.0,1.,x);
	float body = edge*edge*(.35+1.1*smoothstep(.35,.75,streak))+exp(-x*x*40.)*1.3;
	body *= (1.-smoothstep(.35,1.,up))*(1.-smoothstep(.9,1.,abs(UV.x*2.-1.)));
	ALBEDO = mix(light_of(tint),vec3(1.),exp(-x*x*60.)*.6)*body*power;
	ALBEDO = added(ALBEDO,1.);
}
