shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// Inlaid smoke and concentric lathe marks at the center of the gate.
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
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	if (r>1.) { discard; }
	float t = TIME*.018;
	float vapor = noise2d(7.*p+t)*.5 + noise2d(22.*p-t)*.28 + noise2d(64.*p)*.15 + noise2d(144.*p)*.07;
	float bevel = pow(smoothstep(.67,1.,r),2.);
	float specular = max(.0,dot(normalize(p+vec2(.001)),normalize(vec2(.83,-1.))));
	float cut = .5+.5*sin(r*810.);
	float outer = 1.-smoothstep(.86,.94,r);
	vec3 base = vec3(.011,.023,.03) + vec3(.019,.079,.087)*(1.-r*r)*vapor;
	base += vec3(.55,.32,.12)*pow(specular,6.)*(.08+bevel)*vapor;
	base += vec3(.014,.032,.042)*(1.-outer)*cut;
	base *= .53+.47*outer;
	ALBEDO = base*1.1;
}
