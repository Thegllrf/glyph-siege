shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// The sea of metal under the board: plates of dark crust that drift, and what glows between them.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D billow : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 mist : source_color;
uniform vec3 shade : source_color;
uniform float lamp;
uniform float clock;
uniform float drift;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	VERTEX.y += (textureLod(billow,world.xz*.012+drift*.0011,2.).r-.5)*2.2;
}

void fragment() {
	vec2 p = world.xz+vec2(clock*.16,clock*.05);
	vec3 broad = texture(billow,p*.0100+drift*.0006).rgb;
	vec3 swirl = texture(billow,p.yx*.031-drift*.0011).rgb;
	vec2 warp = (broad.gb-.5)*.16+(swirl.gb-.5)*.05;
	float near_crack = texture(grain,p*.021+warp).b;
	float small_crack = texture(grain,p*.058+warp*1.7+.3).b;
	float heat = smoothstep(.36,.70,broad.r*.7+swirl.r*.3); // Whole fields are open, others have cooled.
	float vein = (1.-smoothstep(.0,.050+.16*heat,near_crack))+(1.-smoothstep(.0,.03+.08*heat,small_crack))*.55;
	vein = min(1.,vein*(.35+.85*heat));
	float beat = .85+.15*sin(clock*.7+broad.g*20.);

	// Smoke crawls over the crust and hides some of it.
	float smoke = smoothstep(.44,.72,texture(billow,world.xz*.013-vec2(drift*.0030,clock*.0012)).r*.7+swirl.g*.3);
	vec3 crust = mix(light_of(shade)*.40,light_of(mist)*.26,swirl.r*heat);
	vec3 col = crust+(vec3(1.,.13,.018)*smoothstep(.0,.6,vein)*.75+vec3(1.,.55,.16)*smoothstep(.55,1.,vein))*beat;
	col *= mix(.55,1.,lamp*.45);
	float far = length(world-CAMERA_POSITION_WORLD);
	// Dim around the board, so that the eye stays on it.
	float open = smoothstep(18.,56.,max(abs(world.x),-world.z));
	col *= mix(.42,1.,open);
	col = mix(col,mix(light_of(shade)*.7,light_of(mist),mix(.18,.70,open)),smoke*.78);
	ALBEDO = mix(col,light_of(mist)*1.1,smoothstep(45.,140.,far)*.85);
	ALBEDO = shown(ALBEDO);
}
