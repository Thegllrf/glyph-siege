shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Sparks that rise, ash that sinks or a burst from the ground. All the motion is made here.
// UV: corner. UV2: two numbers of the mote.
#include "res://scene/renderer.gdshaderinc"

uniform int way; // 0 up, 1 down, 2 burst.
uniform float age;
uniform vec3 field = vec3(8.,6.,6.); // Half width, height, half depth.
uniform vec3 tint : source_color;
uniform float size = .035;
varying float glow;

void vertex() {
	float a = UV2.x, b = UV2.y;
	float c = fract(a*57.31+b*13.7), d = fract(a*23.17+b*71.3);
	vec3 at;
	vec3 along = vec3(0.,1.,0.);
	if (way == 2) {
		float angle = a*TAU;
		float speed = 3.+7.*c;
		vec3 v = vec3(cos(angle)*speed*.62,4.+7.*d,sin(angle)*speed*.62);
		float t = age*(.75+.5*b);
		at = v*t+vec3(0.,-9.*t*t,0.);
		glow = (1.-smoothstep(.5,1.3,t))*smoothstep(0.,.03,age)*step(0.,at.y);
		along = normalize(v+vec3(0.,-18.*t,0.));
	} else {
		float pace = (.12+.14*c)*(way == 0 ? 1. : .55);
		float t = age*pace+d;
		float phase = fract(t);
		float height = way == 0 ? phase : 1.-phase;
		at = vec3((a*2.-1.)*field.x,height*field.y,(b*2.-1.)*field.z);
		at.x += sin(age*.8+a*40.)*.35+(way == 0 ? phase*.8 : 0.);
		at.z += sin(age*.6+b*60.)*.30;
		glow = sin(PI*phase)*(.55+.45*sin(age*5.+a*90.));
		glow *= step(1.,t)*smoothstep(0.,.6,age); // The first ones have to start.
		along = vec3(.25*sin(a*30.),1.,0.);
	}
	float own = size*(.55+.9*c)*(way == 1 ? 1.4 : 1.);
	vec3 eye = normalize(CAMERA_POSITION_WORLD-(MODEL_MATRIX*vec4(at,1.)).xyz);
	vec3 side = normalize(cross(along,eye)+vec3(.0001));
	VERTEX = at+(side*(UV.x-.5)+along*(UV.y-.5)*(way == 1 ? 1. : 3.))*own*step(.01,glow);
}

void fragment() {
	float body = 1.-smoothstep(.2,1.,length(UV*2.-1.));
	ALBEDO = light_of(tint)*body*glow*2.2;
	ALBEDO = added(ALBEDO,1.);
}
