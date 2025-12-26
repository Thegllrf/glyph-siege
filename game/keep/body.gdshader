shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
stencil_mode write, compare_always, 2; // The player does not shine through it, see pilot/through.gdshader.
// Lacquer taiji in a cast metal rim. The mesh is precut into shards, see core.gd.
#include "res://scene/renderer.gdshaderinc"

const int SHARDS = 13;
const vec3 EMBER = vec3(1.0, .17, .035);
const vec3 HIT = vec3(1.0, .19, .11);
uniform vec2 seeds[SHARDS];
uniform vec3 tint : source_color;
uniform float elapsed;
uniform float strike;
uniform float wound;
uniform float wreck;
uniform float surge;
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

float stripe(float d, float r, float aa) {
	return 1.0-smoothstep(r-aa, r+aa, abs(d));
}

void vertex() {
	spot = VERTEX;
	if (wreck > 0.0) {
		float a = hash(UV2*41.)*TAU;
		float b = hash(UV2*67.+3.);
		vec3 axis = vec3(cos(a),0.,sin(a));
		float turn = (.09+.23*b)*wreck;
		vec3 pivot = vec3(UV2.x,-.08,UV2.y);
		vec3 arm = VERTEX-pivot;
		VERTEX = pivot + arm*cos(turn) + cross(axis,arm)*sin(turn) + axis*dot(axis,arm)*(1.-cos(turn));
		NORMAL = NORMAL*cos(turn) + cross(axis,NORMAL)*sin(turn) + axis*dot(axis,NORMAL)*(1.-cos(turn));
		VERTEX += vec3(UV2.x*.09,.10*b-.02,UV2.y*.09)*wreck;
	}
}

void fragment() {
	vec2 p = spot.xz;
	float r = length(p);
	float aa = max(.002,fwidth(r)*.8);
	float angle = atan(p.y,p.x+.0001);
	float patina = grain(p*5.)*.5+grain(p*23.)*.32+grain(p*90.)*.18;
	float score = grain(vec2(r*190.,angle*5.));
	float wear = .42+patina*.62+score*.14;

	// Taiji: each half of the seam is one half of a circle with half the radius.
	float spin = elapsed*.16;
	vec2 s = mat2(vec2(cos(spin),sin(spin)),vec2(-sin(spin),cos(spin)))*p/1.24;
	float right = step(0.,s.x);
	float bend = mix(length(s-vec2(0.,.5)),length(s-vec2(0.,-.5)),right)-.5;
	float yang = smoothstep(-aa,aa,mix(bend,-bend,right));
	float dark_eye = length(s-vec2(0.,-.5));
	float pale_eye = length(s-vec2(0.,.5));
	yang = mix(yang,0.,1.-smoothstep(.15-aa,.15+aa,dark_eye));
	yang = mix(yang,1.,1.-smoothstep(.15-aa,.15+aa,pale_eye));
	float seam = stripe(bend,.016,aa)*step(r,1.24);
	float eyes = max(stripe(dark_eye-.15,.017,aa),stripe(pale_eye-.15,.017,aa));
	vec3 lacquer = mix(vec3(.013,.016,.020),vec3(.30,.272,.215)*(.72+.42*patina),yang);
	float inlay = 1.-smoothstep(1.24-aa,1.24+aa,r);

	// Rim: gold lip, iron ring with 24 lamp slots, bronze foot.
	float slot = abs(fract(angle*24./TAU)-.5);
	float lamp = stripe(r-1.47,.028,aa)*(1.-smoothstep(.26,.30,slot));
	float groove = stripe(r-1.40,.007,aa)+stripe(r-1.54,.007,aa)+stripe(slot-.5,.035,.02)*step(1.36,r)*step(r,1.58);
	vec3 iron = vec3(.052,.084,.104);
	vec3 bronze = vec3(.33,.16,.045);
	vec3 gold = vec3(.62,.39,.13);
	vec3 metal = mix(gold,iron,step(1.36,r));
	metal = mix(metal,bronze,max(step(1.58,r),min(1.,groove)));
	ALBEDO = mix(metal*wear*1.35,lacquer,inlay);
	METALLIC = mix(.68,.06,inlay);
	ROUGHNESS = mix(.38+.2*(patina-.4),.24+.13*yang+.12*(patina-.4),inlay);
	NORMAL = normalize(NORMAL+vec3(patina-.5,score-.5,0.)*.09*(1.-inlay*.8));

	// Distance to the closest cut, for the cracks.
	float cut = 9.;
	if (wound+wreck > 0.) {
		int own = 0;
		float best = 9.;
		for (int i = 0; i < SHARDS; i++) {
			float d = distance(p,seeds[i]);
			if (d < best) { best = d; own = i; }
		}
		for (int i = 0; i < SHARDS; i++) {
			if (i != own) {
				vec2 way = seeds[i]-seeds[own];
				cut = min(cut,dot((seeds[i]+seeds[own])*.5-p,normalize(way)));
			}
		}
	}
	float crack = 1.-smoothstep(.012,.012+.03*wound+aa,cut-.012*grain(p*17.));
	float heat = exp(-cut*13.)*(.55+.45*sin(elapsed*7.));

	float alive = 1.-step(.001,wreck);
	float lit = seam*1.1+eyes*.9+lamp*1.+stripe(r-1.24,.012,aa)*.9;
	vec3 glow = mix(light_of(tint),EMBER,min(1.,wound*2.));
	EMISSION = glow*lit*(1.+1.8*surge)*alive;
	EMISSION += EMBER*(crack*2.2+heat*.6)*wound*alive;
	EMISSION += mix(light_of(tint),HIT,.8)*strike*(.10+.7*lit)*alive;
	EMISSION += EMBER*heat*.8*(1.-wreck)*(1.-alive);
	ALBEDO *= (1.-.85*(1.-smoothstep(.02,.075,cut))*wound)*mix(.22,1.,alive);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
