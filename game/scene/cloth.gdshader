shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// Banners. UV: across and down the cloth. UV2.x: phase.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform float clock;
uniform float drift;

// The compatibility renderer tone-maps every light on its own, which swallows dark colours.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float LIFT = 4.;
#else
const float LIFT = 1.;
#endif

void vertex() {
	float free = UV.y*UV.y;
	float t = drift*2.3+UV2.x*17.;
	float swing = sin(t-UV.y*4.6)*.30+sin(t*1.7-UV.y*8.+UV.x*2.)*.10;
	VERTEX += vec3(.34*swing+.22,.05*abs(swing),swing)*free*1.15;
	NORMAL = normalize(vec3(-.35*cos(t-UV.y*4.6),.1,1.));
}

void fragment() {
	vec2 q = UV*vec2(1.,4.);
	float weave = texture(grain,UV*vec2(.5,1.7)).g;
	float side = min(UV.x,1.-UV.x);
	float hem = 1.-smoothstep(.035,.055,abs(side-.10));
	hem = max(hem,1.-smoothstep(.012,.022,abs(UV.y-.055)));
	// A taiji in a ring, and three bars below it.
	vec2 c = (q-vec2(.5,1.05))*2.9;
	float r = length(c);
	float ring = 1.-smoothstep(.05,.09,abs(r-.86));
	float half_side = step(0.,c.x);
	half_side = mix(half_side,1.,step(length(c-vec2(0.,.36)),.36));
	half_side = mix(half_side,0.,step(length(c+vec2(0.,.36)),.36));
	float sign_mark = max(ring,half_side*step(r,.72));
	float bars = step(abs(q.x-.5),.27)*step(abs(q.y-2.45),.42)*step(.5,fract((q.y-2.03)*3.57));
	float gold = max(max(hem,sign_mark),bars*(1.-step(abs(q.x-.5),.04)));
	vec3 silk = mix(vec3(.004,.028,.025),vec3(.007,.052,.045),weave);
	if (UV.y > .90 && abs(UV.x-.5) < (UV.y-.90)*5.) discard;
	ALBEDO = mix(silk*LIFT,vec3(.46,.29,.075),gold)*(FRONT_FACING ? 1. : .7);
	ROUGHNESS = .8;
}
