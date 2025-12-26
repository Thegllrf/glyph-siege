shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, fog_disabled;
#include "res://scene/renderer.gdshaderinc"

uniform float age;
uniform vec3 beats; // written, landed, gone
uniform float radius;
varying vec3 spot;
varying vec2 flat_place;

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

float line(float d, float w) {
	float aa = max(fwidth(d),.004);
	return 1.-smoothstep(w,w+aa,abs(d));
}

void vertex() {
	spot = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	flat_place = spot.xz-MODEL_MATRIX[3].xz;
}

void fragment() {
	// The board ends here. A ring over the void would look detached.
	if (max(abs(spot.x),abs(spot.z))>14.4) { discard; }
	float r = length(flat_place);
	float turn = atan(flat_place.y,flat_place.x+.0001)/TAU+.5;
	vec3 gold = vec3(1.,.60,.17);
	vec3 cinnabar = vec3(1.,.13,.03);
	vec3 light;
	float shade;
	if (age<beats.y) {
		// The reach is drawn while the seal is written, the shadow grows as it falls.
		float drawn = smoothstep(0.,beats.x,age);
		float dash = step(.22,fract(turn*48.));
		light = cinnabar*line(r-radius,.035)*dash*step(turn,drawn)*1.1;
		light += gold*line(r-radius+.22,.012)*step(1.-turn,drawn)*.7;
		vec2 box = abs(flat_place);
		shade = .5*drawn*(1.-smoothstep(1.2,3.6,max(box.x,box.y)));
	} else {
		float t = (age-beats.y)/(beats.z-beats.y);
		float run = min(t/.62,1.);
		float front = mix(1.2,radius,1.-pow(1.-run,2.2));
		float back = front-r;
		float streak = grain(vec2(turn*150.,r*.55))*.6+grain(vec2(turn*420.,r*1.3))*.4;
		float fade = 1.-smoothstep(.55,1.,run);
		float wake = step(0.,back)*exp(-back*.85)*smoothstep(.30,.75,streak);
		float dying = 1.-smoothstep(.62,.9,t);
		light = gold*line(back-.10,.075)*(1.5*fade+.35*dying);
		light += cinnabar*exp(-abs(back)*2.6)*(.55*fade+.10*dying);
		light += mix(cinnabar,gold,.25)*wake*.9*fade;
		shade = .45*wake*fade;
	}
	ALBEDO = light;
	ALPHA = shade;
	ALBEDO = added(ALBEDO, 1.0);
	ALPHA = dimmed(ALPHA);
}
