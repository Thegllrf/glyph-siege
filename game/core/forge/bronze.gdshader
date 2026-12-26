shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://scene/renderer.gdshaderinc"
uniform vec4 tint : source_color;
uniform float metal;
uniform float finish;
varying vec3 billet;

void vertex(){
	billet = VERTEX;
}

float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031,.1030,.0973));
	k += dot(k, k.yzx+33.33);
	return fract((k.x + k.y)*k.z);
}

float noise2d(vec2 p) {
	vec2 t = floor(p);
	vec2 w = smoothstep(vec2(0),vec2(1),fract(p));
	return mix(mix(hash(t),hash(t+vec2(1,0)),w.x),
		mix(hash(t+vec2(0,1)),hash(t+vec2(1,1)),w.x),w.y);
}

void fragment() {
	vec2 plane = billet.xz + billet.y*vec2(.49,.86);
	float patina = noise2d(plane*4.)*.51+noise2d(plane*21.)*.32+noise2d(plane*115.)*.17;
	float score = noise2d(vec2(length(plane)*240., atan(plane.y,plane.x+.00001)*5.));
	float grind = noise2d(plane*vec2(87.,155.));
	float occlusion = .64+.36*smoothstep(-.27,.11,billet.y);
	float grazing = pow(1.-max(0.,dot(NORMAL, VIEW)),3.);
	vec3 albedo = light_of(tint.rgb)*vec3(.77,.85,.93)*(.34+patina*.68+score*.16);
	ALBEDO = albedo*occlusion + vec3(.03,.05,.05)*grazing*.85;
	METALLIC = metal;
	ROUGHNESS = finish+.15*(patina-.45)+.18*(score-.4);
	NORMAL = normalize(NORMAL + vec3(grind-.5,score-.5,0.)*.13);
	ALBEDO = shown(ALBEDO);
}
