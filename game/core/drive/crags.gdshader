shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
}
void fragment() {
	float mist = smoothstep(-3.6, 5., world.y);
	float n = .53*sin(world.x*.78+world.z*.55) + .21*sin(world.x*1.8);
	float glow = exp(-.06*abs(world.x+24.));
	vec3 air = vec3(.145,.174,.175)+glow*vec3(.096,.052,.016);
	ALBEDO = mix(air, pow(COLOR.rgb,vec3(2.2))*.74, .38+.58*mist);
	ALPHA = .96 * smoothstep(-9., -.8, world.y+n*2.5);
}
