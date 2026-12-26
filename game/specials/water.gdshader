shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scene/renderer.gdshaderinc"
// A drop of water: clear in the middle, with a bright edge and a spot of light. Dissolves near the camera.

uniform vec3 tint : source_color = vec3(.42,.86,1.);

void fragment() {
	float edge = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),1.8);
	float spot = smoothstep(.90,.97,dot(NORMAL,normalize(vec3(-.45,.50,.74))));
	float lit = clamp(edge*1.25+spot,0.,1.);
	vec3 c = mix(light_of(tint)*.45,vec3(.80,1.05,1.15),lit);
	ALPHA = cover(c,mix(.38,.96,lit)*smoothstep(3.,6.5,-VERTEX.z));
	ALBEDO = shown(c);
}
