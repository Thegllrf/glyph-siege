shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, shadows_disabled;
// The sky as one mesh around the camera, so that a change of the hour bakes nothing.
#include "res://scene/renderer.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_top : source_color;
uniform vec3 sky_mid : source_color;
uniform vec3 sky_low : source_color;
uniform vec3 shade : source_color;
uniform vec3 sun;
uniform vec3 sun_tint;
uniform vec3 moon;
uniform vec3 moon_tint;
uniform float stars;
uniform vec2 flash;
uniform float clock;
uniform float drift;
varying vec3 ray;

void vertex() {
	ray = VERTEX;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD+VERTEX,1.)).xyz;
}

float rand2(vec2 q) {
	vec3 h = fract(q.xyx*vec3(.1031,.1030,.0973));
	h += dot(h,h.yzx+33.33);
	return fract((h.x+h.y)*h.z);
}

void fragment() {
	vec3 d = normalize(ray);
	vec2 uv = vec2(atan(d.x,-d.z),d.y);
	vec2 slow = vec2(drift*.0016,0.);
	float soft = texture(grain,uv*vec2(.42,1.5)+slow).r;
	float wisp = texture(grain,uv*vec2(.55,4.6)+slow*2.2+soft*.11).r;
	float fine = texture(grain,uv*vec2(2.1,13.)+slow*3.+soft*.2).r;
	float y = uv.y+.05*(soft-.5);
	vec3 col = mix(light_of(sky_low),light_of(sky_mid),smoothstep(-.01,.10,y));
	col = mix(col,light_of(sky_top),smoothstep(.07,.27,y));

	float to_sun = length(uv-sun.xy);
	float to_moon = length(uv-moon.xy);
	vec3 halo = light_of(sun_tint)*(.17*exp(-to_sun*5.)+.12*exp(-to_sun*17.));
	halo += light_of(moon_tint)*(.10*exp(-to_moon*6.)+.16*exp(-to_moon*20.));

	// Stars stay behind the clouds and leave the brightness of the moon alone.
	vec2 grid = uv*vec2(95.,95.);
	vec2 cell = floor(grid);
	float seed = rand2(cell);
	vec2 spot = fract(grid)-.5-.6*(vec2(rand2(cell+7.),rand2(cell+19.))-.5);
	float star = step(.90,seed)*(1.-smoothstep(.02,.10,length(spot)))*(.5+.5*sin(clock*(1.+seed*2.)+seed*90.));
	float cloud = smoothstep(.50,.74,wisp*.72+fine*.28);
	col += vec3(.75,.95,.9)*star*stars*smoothstep(.02,.16,uv.y)*(1.-cloud);

	// Discs. The moon has seas, both sink behind the banks of cloud.
	float aa = fwidth(uv.y)*1.2;
	float disc = 1.-smoothstep(moon.z-aa,moon.z+aa,to_moon);
	vec2 face = (uv-moon.xy)/moon.z;
	float seas = texture(grain,face*.13+vec2(.31,.62)).r;
	float limb = sqrt(max(0.,1.-dot(face,face)));
	vec3 lit = light_of(moon_tint)*(.50+.50*limb)*mix(.38,1.08,smoothstep(.40,.60,seas));
	float veil = cloud*smoothstep(-.6,1.1,-face.y+.35);
	col = mix(col,lit,disc*(1.-.72*veil)*step(.001,moon_tint.r));
	float ball = 1.-smoothstep(sun.z-aa,sun.z+aa,to_sun);
	col = mix(col,light_of(sun_tint),ball*(1.-.5*cloud)*step(.001,sun_tint.r));

	// Clouds take light on the side of the sun or the moon.
	vec3 bank = mix(light_of(shade),mix(light_of(sky_low),light_of(sky_mid),.45),.35+.5*fine)+halo*1.5;
	col = mix(col,bank,cloud*.62*smoothstep(.34,.05,uv.y));
	col += halo;
	float bolt = exp(-pow((uv.x-flash.x)*3.2,2.))*flash.y;
	col += vec3(1.,.62,.50)*bolt*(.10+.9*smoothstep(.42,.72,wisp))*.75;
	ALBEDO = col;
	ALBEDO = shown(ALBEDO);
}
