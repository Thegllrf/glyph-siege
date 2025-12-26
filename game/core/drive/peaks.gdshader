shader_type sky;
// A static sky cubemap. The closer cloud banks live in world space for parallax.
float rand2(vec2 q) {
	vec3 h = fract(q.xyx * vec3(0.1031,0.11369,0.13787));
	h += dot(h, h.yxz + 19.19);
	return fract((h.x+h.y)*h.z);
}
float fog_noise(vec2 q) {
	vec2 f=fract(q), c=floor(q);
	f=f*f*(3.0-2.0*f);
	return mix(mix(rand2(c),rand2(c+vec2(1,0)),f.x),
			   mix(rand2(c+vec2(0,1)),rand2(c+vec2(1)),f.x),f.y);
}
float bank(vec2 q) {
	float k=0.0, a=.51;
	for (int i=0; i<6; i++) {
		k += a*fog_noise(q);
		q = mat2(vec2(1.69,1.24),vec2(-1.24,1.69))*q + vec2(22.7,3.41);
		a *= .496;
	}
	return k;
}
void sky() {
	vec3 d=EYEDIR;
	float x=atan(d.x,-d.z);
	float y=d.y;
	vec2 uv=vec2(x,y);
	vec2 sun=uv-vec2(-.43,.105);
	float sep=length(sun);
	float f=bank(uv*vec2(3.5,5.6)+vec2(2,13));
	float wisps=bank(uv*vec2(8.,29.)+vec2(5.6,3.8)+f*.95);
	vec3 upper=mix(vec3(.016,.055,.100),vec3(.04,.162,.177),f);
	vec3 col=mix(vec3(.74,.55,.38),upper,smoothstep(-.09,.23,y+.085*f));
	float plume=smoothstep(.39,.79, .47*f+.63*wisps);
	col=mix(col,mix(vec3(.78,.51,.30), vec3(.13,.17,.18),smoothstep(.02,.21,y)),plume*.78);
	col+=vec3(1.,.58,.27)*exp(-sep*6.)*.82;
	col+=vec3(3.4,2.15,1.13)*(1.-smoothstep(.050,.051,sep))*(1.2-.83*plume);
	// Three ridgelines with separate frequencies leave a break over the pilot.
	for(int i=0;i<3;i++) {
		float layer=float(i);
		float ridge=bank(vec2(x*(4.+layer*1.8),8.1+layer*3.1));
		float top=.015+.4*(ridge-.25)-layer*.058-.065*exp(-x*x*11.);
		float ink=smoothstep(-.001,.001,top-y);
		float haze=1.-smoothstep(-.107,.12,y+layer*.034+wisps*.04);
		vec3 peak=mix(vec3(.16,.24,.237),vec3(.023,.074,.093),layer*.50);
		peak*=.70+.59*bank(uv*vec2(89.,9.)+vec2(layer,4.));
		peak+=vec3(.44,.24,.12)*exp(-sep*4.4);
		col=mix(col, mix(peak, vec3(.33,.35,.31),haze*.91),ink*.93);
	}
	float sea=bank(uv*vec2(7.,15.)+vec2(20.,3.)+wisps*.86);
	float mask=1.-smoothstep(-.134,.009,y-.126*(sea-.51));
	vec3 fog=mix(vec3(.038,.082,.105),vec3(.78,.66,.45),smoothstep(.26,.89,sea));
	col=mix(col,fog,mask);
	COLOR=mix(vec3(.021,.038,.063),col*.50,smoothstep(-.75,-.08,y));
}
