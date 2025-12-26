// Our shaders think in linear light, as Forward+ does. The compatibility renderer thinks in sRGB: it decodes
// ALBEDO and EMISSION itself, and a Color reaches a uniform as it is, with or without `source_color`.
// So every colour uniform goes through light_of() and the result through shown().
// It also blends in sRGB, where little light over the dark board is lost. For what is not opaque:
// blend_mix: ALPHA = cover(ALBEDO,ALPHA), then shown(). blend_add: added(ALBEDO,ALPHA).
// blend_premul_alpha: added(ALBEDO,1.) and dimmed(ALPHA). Forward+ takes everything as it is.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float BOARD = .02; // Light of the stone that effects lie on.

vec3 shown(vec3 c) {
	c = max(c,vec3(0.));
	return mix(1.055*pow(c,vec3(1./2.4))-.055,12.92*c,lessThan(c,vec3(.0031308)));
}
vec3 light_of(vec3 c) {
	return mix(pow((c+.055)/1.055,vec3(2.4)),c/12.92,lessThan(c,vec3(.04045)));
}
float cover(vec3 c, float alpha) {
	float light = max(c.r,max(c.g,c.b));
	vec3 ends = shown(vec3(BOARD,mix(BOARD,light,alpha),light));
	return abs(light-BOARD) < .01 ? alpha : clamp((ends.y-ends.x)/(ends.z-ends.x),0.,1.);
}
vec3 added(vec3 c, float alpha) {
	return (shown(c*alpha+BOARD)-shown(vec3(BOARD)))/max(alpha,.001);
}
float dimmed(float alpha) {
	return 1.-pow(1.-clamp(alpha,0.,1.),1./2.4);
}
#else
vec3 shown(vec3 c) { return c; }
vec3 light_of(vec3 c) { return c; }
float cover(vec3 c, float alpha) { return alpha; }
vec3 added(vec3 c, float alpha) { return c; }
float dimmed(float alpha) { return alpha; }
#endif
