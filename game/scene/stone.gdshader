shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
stencil_mode write, compare_always, 1; // The player does not shine through it, see pilot/through.gdshader.
#define RIM_SHARE .30
#include "res://scene/stone_light.gdshaderinc"
// Rim of the board, loose slabs and chains: obsidian, old gold, lamps.
// COLOR: albedo. UV: metal, lamp. UV2: phase of a floating piece, 0 for what stands still.

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec4 waves[3];
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform float lamp;
uniform float clock;
varying vec3 world;

// The compatibility renderer tone-maps every light on its own, which swallows dark colours.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
const float LIFT = 3.;
#else
const float LIFT = 1.;
#endif

void vertex() {
	float free = step(.001,UV2.x);
	VERTEX.y += free*.34*sin(clock*.42+UV2.x*6.3);
	VERTEX.x += free*.10*sin(clock*.31+UV2.x*11.);
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 q = world.xz*.19+world.y*vec2(.11,.23);
	vec3 rough = texture(grain,q).rgb;
	float fine = texture(grain,q*4.3).g;
	float wear = rough.g*.6+fine*.4;
	float edge = pow(1.-max(0.,dot(NORMAL,VIEW)),3.);
	vec3 base = pow(COLOR.rgb,vec3(2.2))*mix(1.2,.62,smoothstep(.38,.66,wear));
	ALBEDO = base*mix(LIFT,1.3,UV.x)*(1.-UV.y);
	METALLIC = UV.x;
	ROUGHNESS = .42+.30*wear;
	float ring = max(abs(world.x),abs(world.z));
	vec3 light = pow(COLOR.rgb,vec3(2.2))*UV.y*mix(.55,lamp*1.25,step(COLOR.b,COLOR.r));
	for (int i = 0; i < 3; i++) {
		if (waves[i].w < 3.) {
			float behind = waves[i].w*11.-ring;
			light += waves[i].rgb*UV.y*1.6*smoothstep(-.4,.1,behind)*exp(-max(0.,behind)*.4)*(1.-smoothstep(1.4,2.6,waves[i].w));
		}
	}
	// Lower parts drown in the mist under the board.
	float sunk = 1.-smoothstep(-10.5,-2.6,world.y);
	ALBEDO = mix(ALBEDO,vec3(0.),sunk);
	EMISSION = mix(light+vec3(.010,.018,.018)*edge+base*UV.x*.10,mix(shade,mist,.6),sunk);
	SPECULAR = mix(.25,.0,sunk);
}
