shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, fog_disabled;
#include "res://scene/renderer.gdshaderinc"

uniform float age;
uniform vec3 beats; // written, landed, gone
varying vec2 place;
varying vec3 spot;

float hash(vec2 p) {
	vec3 k = fract(p.xyx * vec3(.1031,.1030,.0973));
	k += dot(k, k.yzx+33.33);
	return fract((k.x + k.y)*k.z);
}

float grain(vec2 p) {
	vec2 a = floor(p), w = fract(p);
	w = w*w*(3.0-2.0*w);
	return mix(mix(hash(a),hash(a+vec2(1,0)),w.x),
		mix(hash(a+vec2(0,1)),hash(a+vec2(1,1)),w.x),w.y);
}

void vertex() {
	place = VERTEX.xy;
	spot = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	// The print ends with the board.
	if (age>=beats.y && max(abs(spot.x),abs(spot.z))>15.4) { discard; }
	// Each stroke takes a third of the writing time, so neighbours overlap.
	float pace = beats.x*.33;
	float ink = (age-UV2.x*(beats.x-pace))/pace-UV.x;
	float burn = smoothstep(beats.y+.30,beats.z,age);
	float ash = grain(place*7.)*.65+grain(place*23.)*.35;
	float left = ash-burn*1.05+.02;
	if (ink<0. || left<0.) { discard; }
	float wet = exp(-ink*2.6);
	float struck = step(beats.y,age);
	float heat = exp(-max(0.,age-beats.y)*6.5);
	float rim = smoothstep(.58,.74,abs(UV.y));
	vec3 gold = vec3(1.,.52,.11);
	vec3 cinnabar = vec3(1.,.09,.02);
	ALBEDO = mix(vec3(.80,.40,.09),vec3(.30,.02,.01),rim)*(.7+.6*ash)*mix(1.,.3,struck);
	METALLIC = .1;
	ROUGHNESS = .6;
	// Gold leaf in a red edge. The print glows at first, cools to red and burns away.
	vec3 leaf = mix(gold*.50,cinnabar*.20,rim)+gold*wet*1.3;
	vec3 mark = mix(mix(gold*.55,cinnabar*.75,rim),gold*1.5,heat)*(1.-.6*burn);
	mark += cinnabar*(1.-smoothstep(0.,.12,left))*burn*1.4;
	EMISSION = mix(leaf,mark,struck);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
