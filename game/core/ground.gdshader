shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Polished obsidian with inlaid gold. The grooves carry jade light away from the core.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 waves[3]; // Colour and age of the pulses.
uniform float clock;
uniform float drift;
varying vec2 pos;

const vec3 GOLD = vec3(.584,.361,.069);
const vec3 JADE = vec3(.047,.913,.686);
// One key of the fret along the border, a row per number.
const int FRET[7] = {127, 1, 125, 69, 93, 65, 127};

void vertex() {
	pos = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

float hash(vec2 p) {
	vec3 k = fract(p.xyx*vec3(.1031,.1030,.0973));
	k += dot(k,k.yzx+33.33);
	return fract((k.x+k.y)*k.z);
}

float stripe(float d, float r) {
	float aa = max(.001,fwidth(d)*.7);
	return 1.-smoothstep(r-aa,r+aa,abs(d));
}

void fragment() {
	vec2 p = pos;
	vec2 cell = vec2(3.5,28./9.);
	vec2 uv = p/cell+vec2(0,.5);
	vec2 id = floor(uv);
	vec2 side = (fract(uv)-.5)*cell;
	vec2 m = cell*.5-abs(side);
	vec2 mark = abs(floor(uv+.5)-vec2(0,.5));
	float border = max(abs(p.x),abs(p.y));
	float inside = step(border,14.04);
	float r = length(p);

	vec3 broad = texture(grain,p*.037).rgb;
	vec3 fine = texture(grain,p*.21+broad.rg*.06).rgb;
	float roll = hash(id+2.5);
	float wear = fine.g*.62+broad.r*.38;

	// The river breaks only the inner files. Its bed is jade glass with a slow current.
	float river = step(abs(p.y),cell.y*.5)*inside;
	float gate = 1.-river*step(abs(p.x),13.92);
	float file = mix(9.,m.x,gate);
	float line = min(m.y,file);
	float cut = min(line,(m.x+m.y-.30)*.7071+9.*(1.-gate));

	// Stone. Every slab has its own depth of colour and its own polish.
	vec3 stone = mix(vec3(.0100,.0125,.0140),vec3(.0400,.0480,.0505),broad.r*.75+roll*.35);
	stone += vec3(.000,.008,.007)*smoothstep(.50,.72,broad.r);
	float vein = 1.-abs(broad.g*2.-1.);
	stone += vec3(.030,.044,.041)*smoothstep(.965,1.,vein)*fine.r;
	float current = 1.-abs(texture(grain,vec2(p.x*.030-drift*.004,p.y*.17)+fine.rg*.03).r*2.-1.);
	stone = mix(stone,vec3(.004,.021,.021)+vec3(.006,.055,.047)*smoothstep(.86,1.,current),river);

	// Gold sits in a groove. Its edges are chewed away where the wear is high.
	float bite = smoothstep(.44,.66,wear)*.012;
	float groove = 1.-smoothstep(.050,.078,cut);
	float inlay = stripe(line,.027-bite);
	float hair = stripe(cut-.155,.0065)*smoothstep(.62,.42,wear);
	float soldier = (1.-step(.1,abs(mark.y-1.5)))*(1.-mod(mark.x,2.));
	float cannon = (1.-step(.1,abs(mark.y-2.5)))*(1.-step(.1,abs(mark.x-3.)));
	float station = stripe(min(m.x,m.y)-.245,.020)*step(max(m.x,m.y),.62)*max(soldier,cannon)*gate;
	float knot = m.x+m.y;
	float gem = (stripe(knot-.215,.017)+stripe(knot,.085))*gate;
	float palace = stripe((abs(p.x)/cell.x-abs(abs(p.y)/cell.y-3.5))*2.32,.024)
		*step(abs(p.x),3.54)*step(7.72,abs(p.y));
	float bank = stripe(abs(p.y)-1.46,.020)+stripe(abs(p.y)-1.36,.008);
	float brass = max(max(inlay,palace),max(max(station,gem),bank))*inside;

	// The rings around the centre stay visible when the core is away.
	float angle = atan(p.y,p.x+.001);
	float dial = stripe(r-1.11,.022)+stripe(r-1.20,.009)+stripe(r-.81,.012);
	dial += stripe(r-.987,.063)*stripe(sin(24.*angle),.14)+stripe(r-.68,.05)*stripe(sin(4.*angle),.17);
	dial += stripe(r-3.05,.014)+stripe(r-3.20,.046)*stripe(sin(36.*angle),.12);

	// Fret between two gold rails along the edge.
	vec2 along = abs(p.x) > abs(p.y) ? vec2(p.y,border) : vec2(p.x,border);
	vec2 key = vec2(fract(along.x/.42),(along.y-14.10)/.24);
	int row = int(clamp(key.y*7.,0.,6.));
	float bits = float((FRET[row]>>int(key.x*8.))&1)*step(0.,key.y)*step(key.y,1.);
	float blur = smoothstep(.02,.07,max(fwidth(along.x),fwidth(along.y)));
	float fret = mix(bits,.45*step(0.,key.y)*step(key.y,1.),blur);
	float frame = stripe(border-14.05,.020)+stripe(border-14.385,.022);
	brass = min(1.,brass+dial*.9+frame+fret*.62);

	float tarnish = smoothstep(.40,.64,wear);
	vec3 gold = GOLD*mix(1.05,.34,tarnish);
	ALBEDO = mix(stone*(1.-.75*groove),gold,brass);
	ALBEDO = mix(ALBEDO,GOLD*.5,hair*.5*inside*(1.-river));

	// Relief: slabs round off towards the groove, the inlay stands a little proud of it.
	vec2 slope = vec2(dFdx(cut),dFdy(cut));
	float bevel = (1.-smoothstep(.075,.135,cut))*smoothstep(.040,.075,cut)*inside;
	NORMAL = normalize(NORMAL-vec3(normalize(slope+vec2(.00001))*vec2(1.,-1.)*bevel*.42,0.)
		+vec3(fine.g-.5,fine.r-.5,0.)*.035);
	METALLIC = brass*.72;
	ROUGHNESS = mix(.27+.20*fine.g+.16*roll,.38+.25*tarnish,brass);
	SPECULAR = .36;

	// Light in the grooves: a slow breath near the core and the pulses that leave it.
	float channel = max(max(1.-smoothstep(.016,.060,cut),palace),frame*.6)*(1.-inlay*.35);
	channel = max(channel,(stripe(r-3.05,.03)+stripe(knot,.10)*gate*inside));
	vec3 glow = JADE*channel*(.020+.075*exp(-max(0.,r-2.6)*.42)*(.75+.25*sin(clock*1.3-r*.9)));
	for (int i = 0; i < 3; i++) {
		if (waves[i].w < 3.) {
			float behind = waves[i].w*11.-r;
			float body = smoothstep(-.35,.10,behind)*exp(-max(0.,behind)*.55);
			float fade = 1.-smoothstep(1.2,2.3,waves[i].w);
			glow += waves[i].rgb*body*fade*(channel*1.9+.035);
		}
	}
	EMISSION = glow+GOLD*brass*.11*(1.-.55*tarnish);
}

// The rim light belongs to the units. The stone only keeps a trace of it, so that they stand out.
void light() {
	float behind = step((INV_VIEW_MATRIX*vec4(LIGHT,0.)).z,0.);
	float share = LIGHT_IS_DIRECTIONAL ? mix(1.,.16,behind) : 1.;
	vec3 power = LIGHT_COLOR*ATTENUATION*share;
	float facing = max(0.,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += power*facing/PI;
	float shine = max(0.,dot(NORMAL,normalize(LIGHT+VIEW)));
	float tight = mix(260.,18.,ROUGHNESS);
	SPECULAR_LIGHT += power*facing*pow(shine,tight)*(.05+.60*METALLIC)*SPECULAR_AMOUNT;
}
