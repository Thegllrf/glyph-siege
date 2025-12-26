// The surface of a mech in the light of its 命格. The maps are those of the machine: gold trims, jade panels
// and dark metal are told apart by their colour, so nothing has to be painted again.
// Order of the elements 金 木 水 火 土.
uniform sampler2D paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable; // AO, roughness, metal
uniform sampler2D lamps : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float power = 1.4; // Of the lamps, as the machine breathes.
uniform int kind = 1; // As in five/wheel.gd: 1 one element, 2 相生, 3 相冲, 4 混元.
uniform int lead = 0;
uniform int second = 0;
uniform float depth = .6; // 1 with 30 tokens.
uniform float front = 9.; // The new material rises from the ground to this height, in metres.

const vec3 TRIM[5] = {vec3(1.,.90,.62), vec3(.30,.62,.22), vec3(.52,.78,.95), vec3(.98,.48,.10), vec3(.62,.40,.20)};
const vec3 PANEL[5] = {vec3(.42,.30,.12), vec3(.02,.26,.06), vec3(.02,.13,.34), vec3(.17,.030,.006), vec3(.24,.13,.05)};
const vec3 METAL[5] = {vec3(2.3,2.0,1.5), vec3(.8,1.5,.9), vec3(.8,1.4,2.3), vec3(1.3,.8,.7), vec3(2.6,1.8,1.2)};
const vec3 GLOW[5] = {vec3(1.,.80,.36), vec3(.05,1.,.22), vec3(.05,.52,1.), vec3(1.,.31,.02), vec3(.95,.42,.10)};
// The lines in the dark metal: how dense, how fast they flow, how bright.
const vec3 GRAIN[5] = {vec3(.5,7.,.5), vec3(1.5,.8,1.5), vec3(1.1,1.6,1.1), vec3(1.9), vec3(1.2)};
const vec2 LINES[5] = {vec2(.35,.35), vec2(.05,.75), vec2(.55,.65), vec2(.22,1.5), vec2(0.,.6)};

varying vec3 place;
varying float high;

float dice(vec3 p) {
	p = fract(p*.3183+vec3(.1,.17,.13));
	p *= 17.;
	return fract(p.x*p.y*p.z*(p.x+p.y+p.z));
}

float cloud(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p-i;
	f = f*f*(3.-2.*f);
	return mix(mix(mix(dice(i),dice(i+vec3(1,0,0)),f.x),mix(dice(i+vec3(0,1,0)),dice(i+vec3(1,1,0)),f.x),f.y),
		mix(mix(dice(i+vec3(0,0,1)),dice(i+vec3(1,0,1)),f.x),mix(dice(i+vec3(0,1,1)),dice(i+vec3(1,1,1)),f.x),f.y),f.z);
}

// The two elements at a point and how much of the second one.
vec3 elements(float mist, float time) {
	if (kind == 2) // The one that feeds is below, its light rises into the other.
		return vec3(float(lead),float(second),smoothstep(.35,.65,high*.30+mist*.3-.05+.10*sin(time*1.3-high*2.)));
	if (kind == 3) // They do not fit together.
		return vec3(float(lead),float(second),step(.5,cloud(place*1.1+floor(time*3.)*7.)));
	if (kind == 4) { // 金 feeds 水 feeds 木 feeds 火 feeds 土 feeds 金.
		int ring[5] = {0,2,1,3,4};
		float at = fract(high*.22+mist*.12-time*.10)*5.;
		int i = int(at);
		return vec3(float(ring[i]),float(ring[(i+1)%5]),smoothstep(.55,1.,fract(at)));
	}
	return vec3(float(lead),float(lead),0.);
}

float flicker(float time) {
	return kind == 3 ? .45+.9*step(.4,dice(vec3(floor(time*13.),3.,1.))) : 1.;
}
