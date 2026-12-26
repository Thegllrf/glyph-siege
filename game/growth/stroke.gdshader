shader_type spatial;
// The strokes stay pale, only their light changes. Stencil 1 as in arena.gd.
stencil_mode write, 1;
#include "res://scene/renderer.gdshaderinc"
#include "res://growth/skin.gdshaderinc"

void vertex() {
	place = VERTEX;
	high = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

void fragment() {
	vec3 base = light_of(texture(paint,UV).rgb);
	vec3 lamp = light_of(texture(lamps,UV).rgb);
	vec4 parts = texture(surface,UV);
	vec3 who = elements(.5,TIME);
	vec3 glow = mix(GLOW[int(who.x)],GLOW[int(who.y)],who.z);
	float fresh = step(high,front);
	float bright = max(lamp.r,max(lamp.g,lamp.b));
	vec3 light = mix(lamp,glow*bright,fresh)*power*mix(1.,flicker(TIME),fresh);
	light += glow*1.5*smoothstep(.35,0.,front-high)*fresh;
	ALBEDO = shown(base*mix(vec3(1.),.86+.2*glow,fresh*depth));
	EMISSION = shown(light);
	NORMAL_MAP = texture(relief,UV).rgb;
	AO = parts.r;
	ROUGHNESS = parts.g;
	METALLIC = parts.b;
}
