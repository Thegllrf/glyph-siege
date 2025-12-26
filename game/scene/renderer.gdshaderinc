// Our shaders think in linear light, as Forward+ does. The compatibility renderer thinks in sRGB: it decodes
// ALBEDO and EMISSION itself, and a Color reaches a uniform as it is, with or without `source_color`.
// So every colour uniform goes through light_of() and the result through shown().
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 shown(vec3 c) {
	c = max(c,vec3(0.));
	return mix(1.055*pow(c,vec3(1./2.4))-.055,12.92*c,lessThan(c,vec3(.0031308)));
}
vec3 light_of(vec3 c) {
	return mix(pow((c+.055)/1.055,vec3(2.4)),c/12.92,lessThan(c,vec3(.04045)));
}
#else
vec3 shown(vec3 c) { return c; }
vec3 light_of(vec3 c) { return c; }
#endif
