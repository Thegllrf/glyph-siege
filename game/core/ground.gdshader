shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
varying vec2 pos;
void vertex() {
	pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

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

float stripe(float d, float r) {
	float aa = max(.001,fwidth(d)*.7);
	return 1.0-smoothstep(r-aa, r+aa, abs(d));
}

void fragment() {
	vec2 p = pos;
	vec2 cell = vec2(3.5,28.0/9.0);
	vec2 uv = p/cell+vec2(0,.5);
	vec2 id = floor(uv);
	vec2 side = (fract(uv)-.5)*cell;
	vec2 m = cell*.5 - abs(side);
	vec2 mark = abs(floor(uv+.5)-vec2(0,.5));
	float border = max(abs(p.x),abs(p.y));

	// Octagonal slab reveals, fasteners, routed channels and rolled edges.
	float d = min(min(m.x,m.y), (m.x+m.y-.25)*.7071);
	float edge = stripe(d-.063,.022);
	float recess = 1.0-smoothstep(.017,.051,d);
	float screw = length(m-vec2(.23,.145));
	float key = stripe(min(m.x,m.y)-.105,.018) * stripe(min(abs(side.x),abs(side.y)),.29);
	float rib = stripe(min(abs(side.x),abs(side.y)),.009);
	float seam = .42*stripe(d-.135,.008)+.3*rib+.85*stripe(screw,.038)+.68*key;
	float lip = stripe(screw-.048,.008) + edge;

	// The river breaks only interior vertical files. Each palace spans 2 x 2.
	float river = step(abs(p.y),cell.y*.5);
	float line = max(stripe(m.y,.016), stripe(m.x,.016)*(1.-river*step(abs(p.x),13.92)));
	float palace = stripe((abs(p.x)/cell.x - abs(abs(p.y)/cell.y-3.5))*2.32,.025)
		*step(abs(p.x),3.54)*step(7.72,abs(p.y));
	float soldier = (1.-step(.1,abs(mark.y-1.5)))*(1.-mod(mark.x,2.));
	float cannon = (1.-step(.1,abs(mark.y-2.5)))*(1.-step(.1,abs(mark.x-3.)));
	float bracket = stripe(min(m.x,m.y)-.10,.026)*step(max(m.x,m.y),.36);
	float station = bracket*max(soldier,cannon);
	float rail = stripe(abs(p.y)-1.64,.024)+stripe(abs(p.y)-1.40,.011);
	float brass = min(1.,max(palace,.7*line)+station+rail*.67)*step(border,14.04);
	float lane = stripe(abs(p.y)-1.24,.013)*step(.68,fract(p.x*2.));

	// Etched compass in the river and directional wear in each metal billet.
	float r = length(p);
	float angle = atan(p.y,p.x+.001);
	float dial = stripe(r-1.11,.022)+stripe(r-1.20,.009)+stripe(r-.81,.012);
	dial += stripe(r-.987,.063)*stripe(sin(24.*angle),.14);
	dial += stripe(r-.68,.05)*stripe(sin(4.*angle),.17);
	float roll = hash(id+2.5);
	vec2 brush = mix(p,p.yx,step(.55,roll));
	float dust = grain(p*1.04)*.48+grain(p*5.81)*.28+grain(p*29.)*.24;
	float scuff = grain(brush*vec2(3.6,96.))-.5;
	float wear = 0.65*dust+0.25*roll+0.1*scuff;
	float light = .84+.19*sin(.53*p.x-.22*p.y)+.11*cos(p.y*.74);
	vec3 steel = mix(vec3(.015,.019,.022),vec3(.101,.116,.122),wear)*light;
	steel *= 1.0-.67*recess-.69*seam+.47*lip;
	steel = mix(steel,vec3(.015,.034,.035),river*.35);
	vec3 gold = vec3(.27,.155,.057)*(.55+.85*wear);
	ALBEDO = mix(steel,gold,min(1., brass*.78+dial*.84+lane));
	float bevel = stripe(d-.037,.025);
	vec2 slope = vec2(dFdx(d),dFdy(d));
	NORMAL = normalize(NORMAL - vec3(normalize(slope+vec2(.0001))*bevel*.46,0.0));
	METALLIC = .49+.25*brass;
	ROUGHNESS = .67-.22*wear-.18*lip+.06*scuff;
	float edge_strip = stripe(border-14.02,.030);
	float flags = stripe(border-14.22,.092)*step(.54,fract((p.x+p.y)*1.8));
	EMISSION = vec3(.090,.054,.018)*(palace+.44*line+station+rail*.4+dial*.58)
		+vec3(.035,.62,.48)*(edge_strip+flags*.47+lane*.26);
}
