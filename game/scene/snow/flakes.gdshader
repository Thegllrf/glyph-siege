shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Falling snow. The flakes live in a box that the camera carries along, but they stay where they are in the
// world when it moves. VERTEX: place in the box from 0 to 1. UV: corner. UV2.x: seed.
#include "res://scene/renderer.gdshaderinc"

uniform vec3 mist : source_color;
uniform vec3 key : source_color;
uniform float embers; // How much of it falls.
uniform float wind;
uniform float clock;
uniform float drift;
varying float glow;

const vec3 BOX = vec3(52.,22.,46.);

void vertex() {
	float seed = UV2.x;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 ahead = -INV_VIEW_MATRIX[2].xyz;
	vec3 corner = eye+vec3(ahead.x,ahead.y*.45,ahead.z)*BOX*.42-BOX*.5;
	float pace = 1.3+1.1*fract(seed*3.7);
	vec3 way = vec3(drift*(1.1+.7*fract(seed*9.1)),-clock*pace,drift*.25);
	vec3 at = VERTEX*BOX+way+vec3(sin(clock*.9+seed*60.)*.35,0.,cos(clock*.7+seed*80.)*.35);
	at = corner+mod(at-corner,BOX);
	float far = length(at-eye);
	float here = step(fract(seed*13.7),embers);
	// Nothing close to the lens, nothing below the floor of the valley.
	glow = here*smoothstep(4.,7.5,far)*smoothstep(34.,22.,far)*smoothstep(-9.,-6.,at.y)*(.55+.45*fract(seed*5.3));
	float size = (.016+.020*fract(seed*7.9))*step(.01,glow);
	vec2 q = (UV-.5)*2.*size;
	// In a strong wind they become short strokes along their way.
	vec3 run = mat3(VIEW_MATRIX)*vec3(wind*1.4,-pace,wind*.25);
	vec2 along = normalize(run.xy+vec2(.0001,0.));
	q = along*q.x*(1.+.75*max(0.,wind-1.))+vec2(-along.y,along.x)*q.y;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(at+(INV_VIEW_MATRIX*vec4(q,0.,0.)).xyz,1.)).xyz;
}

void fragment() {
	float body = 1.-smoothstep(.30,1.,length((UV-.5)*2.));
	ALBEDO = mix(light_of(mist),light_of(key),.55)*.85;
	ALPHA = cover(ALBEDO,body*glow*.62);
	ALBEDO = shown(ALBEDO);
}
