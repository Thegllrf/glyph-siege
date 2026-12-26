shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// Backlit dust caught in high windows behind the mechanism.
float rand2(vec2 p) {
	return fract(sin(dot(p,vec2(47.744,91.363)))*27.795);
}

float cloud(vec2 p) {
	vec2 t = floor(p);
	vec2 w = smoothstep(vec2(0),vec2(1),fract(p));
	return mix(mix(rand2(t),rand2(t+vec2(1,0)),w.x),
		mix(rand2(t+vec2(0,1)),rand2(t+vec2(1,1)),w.x),w.y);
}

void fragment() {
	vec2 p = (UV-.5)*vec2(2.,1.);
	float t = TIME*.011;
	float wind = p.x+.67*p.y;
	float veil = cloud(p*5.+t)+cloud(p*13.-t)*.4+cloud(p*33.+t)*.17;
	float rays = cloud(vec2(wind*38.,t))*.65+cloud(vec2(wind*109.,t))*.35;
	float flare = exp(-length((p-vec2(.08,-.21))*vec2(3.2,5.)));
	float pool = exp(-length(p*vec2(7.,5.7)));
	vec3 amber = vec3(1.,.62,.28);
	vec3 stage = vec3(.009,.015,.019) + vec3(.028,.060,.070)*veil;
	stage += (veil*.68+.34)*(.33+pow(rays,2.)*1.78)*flare*amber*.65;
	stage += pool*vec3(.05,.20,.19);
	ALBEDO = stage*.32;
}
