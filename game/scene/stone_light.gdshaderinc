// The rim light belongs to the units. Stone only takes RIM_SHARE of it, so that they stand out.
void light() {
	float behind = step((INV_VIEW_MATRIX*vec4(LIGHT,0.)).z,0.);
	float share = LIGHT_IS_DIRECTIONAL ? mix(1.,RIM_SHARE,behind) : 1.;
	vec3 power = LIGHT_COLOR*ATTENUATION*share;
	float facing = max(0.,dot(NORMAL,LIGHT));
	DIFFUSE_LIGHT += power*facing/PI;
	float shine = max(0.,dot(NORMAL,normalize(LIGHT+VIEW)));
	float tight = mix(260.,18.,ROUGHNESS);
	SPECULAR_LIGHT += power*facing*pow(shine,tight)*(.05+.60*METALLIC)*SPECULAR_AMOUNT;
}
