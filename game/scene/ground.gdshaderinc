// The board of every battlefield: the same lines in the same places on another stone.
// FIELD: 0 obsidian over the clouds, 1 slate and ice, 2 iron over the furnace.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 waves[3]; // Colour and age of the pulses.
uniform float clock;
uniform float drift;
uniform float lamp;
uniform vec3 mist : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
varying vec2 pos;

const vec3 GOLD = vec3(.640,.345,.075);
const vec3 BRONZE = vec3(.060,.040,.021);
const vec3 JADE = vec3(.047,.913,.686);
// One key of the fret along the border, a row per number.
const int FRET[7] = {127, 1, 125, 69, 93, 65, 127};

void vertex() {
	pos = VERTEX.xz; // Of the board as in the siege. In the short modes the whole of it is scaled.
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

// What stands on the rim comes back in the polish: lanterns, the dark rail, the sun or the moon.
// It needs a flat view, so the high camera sees a calm board.
vec3 mirror(vec3 at, vec3 bounce) {
	float wall = min((sign(bounce.x)*15.36-at.x)/bounce.x,(-15.36-at.z)/min(bounce.z,-.0001));
	vec3 hit = at+bounce*wall;
	float along = abs(hit.x) > 15.3 ? hit.z : hit.x;
	float side = (fract(along/4.8+.5)-.5)*4.8;
	float high = hit.y-.86;
	vec3 seen = vec3(1.,.43,.12)*lamp*(exp(-side*side*9.-high*high*2.2)*.9+exp(-side*side*1.3-high*high*.5)*.10);
	vec2 far = vec2(atan(bounce.x,-bounce.z),bounce.y);
	vec3 orbs = light_of(sun_tint)*exp(-length((far-sun.xy)*vec2(1.,.55))*9.)*step(-.02,sun.y)
		+light_of(moon_tint)*exp(-length((far-moon.xy)*vec2(1.,.55))*10.)*step(-.02,moon.y);
	float open = smoothstep(.45,.95,hit.y);
	return seen+(orbs*.75+light_of(mist)*.10)*open;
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

	// Stone. Every slab has its own colour and polish. A second layer lies below the surface: it slides
	// under the first one when the camera moves.
	vec3 eye = normalize(vec3(p.x,0.,p.y)-CAMERA_POSITION_WORLD);
	vec2 sink = eye.xz/max(.25,-eye.y);
	float deep = texture(grain,(p+sink*.55)*.062+roll*.7).r;
	float smoke = smoothstep(.30,.80,deep*.88+texture(grain,(p+sink*.30)*.11-roll).g*.12);
	float vein = 1.-abs(texture(grain,(p+sink*.18)*.045+roll*3.1).g*2.-1.);
#if FIELD == 1
	// Slate, swept by the wind. Powder lies in the corners and along the walls.
	vec3 stone = mix(vec3(.0220,.0265,.0310),vec3(.0430,.0535,.0620),smoke)*mix(.76,1.24,roll); // Light enough for dark wheels, grey enough for the blue 水.
	stone += vec3(.030,.050,.066)*smoothstep(.960,1.,vein)*smoke;
	float ripple = texture(grain,p*vec2(.085,.36)+broad.gb*.10).r;
	float powder = smoothstep(.57,.76,broad.r*.36+ripple*.44+fine.r*.18+.26*smoothstep(10.5,14.2,border)-.06*smoothstep(.2,.9,cut));
	vec3 snow = vec3(.034,.050,.068)*(.62+.50*fine.g+.40*ripple);
#elif FIELD == 2
	// Cast iron, worn bare where feet drag over it, with rivets and a tread.
	vec3 stone = mix(vec3(.0185,.0197,.0228),vec3(.0410,.0438,.0490),smoke)*mix(.72,1.28,roll);
	vec2 weave = p*4.6;
	vec2 bar = fract(weave)-.5;
	bar = mod(floor(weave.x)+floor(weave.y),2.) > .5 ? bar.yx : bar;
	float tread = (1.-smoothstep(.07,.13,abs(bar.x)))*(1.-smoothstep(.28,.36,abs(bar.y)))*step(.45,roll)
		*smoothstep(.30,.44,cut)*smoothstep(.06,.012,fwidth(p.x)+fwidth(p.y));
	vec2 stud = vec2(m.x < m.y ? m.x : m.y,m.x < m.y ? side.y : side.x);
	stud.y = (fract(stud.y/.39)-.5)*.39;
	stud -= vec2(.245,0.);
	float rivet = (1.-smoothstep(.040,.056,length(stud)))*step(.30,m.x+m.y);
	float worn = texture(grain,p*vec2(.62,.030)+roll*vec2(5.,3.)).g; // Drag marks along one way.
	stone *= .80+.45*smoothstep(.35,.70,worn)+tread*.80+rivet*(1.3+18.*(stud.x-stud.y));
	stone += vec3(.016,.017,.019)*smoothstep(.975,1.,vein)*smoothstep(.45,.7,fine.g);
	stone = mix(stone,vec3(.021,.0145,.0105),.55*smoothstep(.52,.70,fine.r*.6+broad.g*.4)*smoothstep(.75,.15,cut)); // Old rust at the seams.
#else
	vec3 stone = mix(vec3(.0230,.0360,.0450),vec3(.0400,.0700,.0860),smoke)*mix(.76,1.24,roll); // Slate, light enough for a dark machine to stand out.
	stone += vec3(.014,.046,.058)*smoothstep(.970,1.,vein)*smoke;
#endif
	stone *= mix(.55,1.,smoothstep(.06,.62,cut)); // Dark towards the grooves.
	stone *= mix(1.50,.76,smoothstep(3.,16.,r));
	float current = 1.-abs(texture(grain,vec2(p.x*.030-drift*.004,p.y*.17)+fine.rg*.03).r*2.-1.);
#if FIELD == 1
	stone = mix(stone,snow,powder*.62);
	// Ice: black water far below, cracks at two depths, a little snow blown across.
	float split = texture(grain,(p+sink*.10)*.105+broad.rg*.05).b;
	float crack = (1.-smoothstep(.010,.050,split))*.9+(1.-smoothstep(.015,.085,texture(grain,(p+sink*.75)*.067+.4).b))*.35;
	vec3 ice = mix(vec3(.005,.020,.036),vec3(.022,.072,.105),deep)+vec3(.070,.135,.150)*crack;
	ice = mix(ice,vec3(.075,.105,.130),smoothstep(.56,.74,ripple)*.6);
	stone = mix(stone,ice,river);
#elif FIELD == 2
	// The quench: black water under a grating.
	vec2 mesh = abs(fract(vec2(p.x/.35,p.y/.518)+.5)-.5)*vec2(.35,.518);
	float grate = 1.-smoothstep(.030,.044,min(mesh.x,mesh.y+.012));
	vec3 quench = vec3(.002,.012,.013)+vec3(.004,.040,.038)*smoothstep(.84,1.,current);
	stone = mix(stone,mix(quench,vec3(.020,.021,.023),grate*smoothstep(.16,.04,fwidth(p.x)+fwidth(p.y))),river);
#else
	stone = mix(stone,vec3(.003,.018,.018)+vec3(.005,.043,.037)*smoothstep(.86,1.,current),river);
#endif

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
	float lines = max(max(inlay,palace),max(station,gem))*inside;
	float brass = bank*inside;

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
	brass = min(1.,brass+dial*.9+frame+fret*.45);
	lines *= 1.-brass;

	float tarnish = smoothstep(.40,.64,wear);
	vec3 gold = GOLD*mix(1.05,.34,tarnish);
	ALBEDO = mix(stone*(1.-.75*groove),BRONZE*mix(1.2,.5,tarnish),lines);
	ALBEDO = mix(ALBEDO,BRONZE*.7,hair*.5*inside*(1.-river));
	ALBEDO = mix(ALBEDO,gold,brass);

	// Relief: slabs round off towards the groove, the inlay stands a little proud of it.
	vec2 slope = vec2(dFdx(cut),dFdy(cut));
	float bevel = (1.-smoothstep(.075,.135,cut))*smoothstep(.040,.075,cut)*inside;
#if FIELD == 1
	ALBEDO = mix(ALBEDO,snow,powder*.5*(1.-river)*(1.-.6*brass));
#endif
	NORMAL = normalize(NORMAL-vec3(normalize(slope+vec2(.00001))*vec2(1.,-1.)*bevel*.42,0.)
		+vec3(fine.g-.5,fine.r-.5,0.)*.035);
	ALBEDO *= mix(1.,1.08,brass);
	METALLIC = brass*.52+lines*.35;
#if FIELD == 1
	ROUGHNESS = mix(mix(.34+.20*fine.g+.14*roll,.85,powder*(1.-river)),.38+.25*tarnish,brass);
	ROUGHNESS = mix(ROUGHNESS,.16+.25*fine.g,river*(1.-brass));
#elif FIELD == 2
	ROUGHNESS = mix(.40+.22*fine.g+.14*roll,.38+.25*tarnish,brass);
#else
	ROUGHNESS = mix(.27+.20*fine.g+.16*roll,.38+.25*tarnish,brass);
#endif
	SPECULAR = .36;
	AO = mix(.40,1.,brass); // Shadows on the stone stay deep.

	// Light in the grooves: a slow breath near the core and the pulses that leave it.
	float channel = max(max(1.-smoothstep(.016,.060,cut),palace),frame*.6)*(1.-inlay*.35);
	float run = channel; // What the pulses fill: the thin lines without the knots.
	channel = max(channel,(stripe(r-3.05,.03)+stripe(knot,.10)*gate*inside));
	vec3 glow = JADE*channel*(.002+.055*exp(-max(0.,r-2.6)*.42)*(.75+.25*sin(clock*1.3-r*.9)));
	for (int i = 0; i < 3; i++) {
		if (waves[i].w < 3.) {
			float behind = waves[i].w*11.-r;
			float body = smoothstep(-.35,.10,behind)*exp(-max(0.,behind)*1.1);
			float fade = 1.-smoothstep(1.2,2.3,waves[i].w);
			glow += waves[i].rgb*body*fade*(run*.85+.022);
		}
	}
	vec3 at = vec3(p.x,0.,p.y);
	vec3 bounce = normalize(reflect(eye,normalize(vec3((fine.g-.5)*.05,1.,(fine.r-.5)*.07))));
	float graze = pow(1.-max(0.,-eye.y),4.);
	if (graze > .004) // Nothing to see from above.
		glow += mirror(at,bounce)*graze*(.55-.25*fine.g)*(1.-.6*brass)*(1.-.35*roll);
	EMISSION = glow+GOLD*brass*.07*(1.-.55*tarnish);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
