shader_type spatial;
// The machine below the character. Stencil 2 as in arena.gd: its strokes do not shine through it.
stencil_mode write, 2;
#include "res://scene/renderer.gdshaderinc"
#include "res://growth/skin.gdshaderinc"

void vertex() {
	place = VERTEX;
	high = (MODEL_MATRIX*vec4(VERTEX,1.)).y;
}

void fragment() {
	vec3 base = light_of(texture(paint,UV).rgb);
	vec3 lamp = light_of(texture(lamps,UV).rgb);
	vec4 parts = texture(surface,UV);
	float mist = cloud(place*.9);
	vec3 who = elements(mist,TIME);
	int a = int(who.x);
	int b = int(who.y);
	float gold = smoothstep(.45,.75,(base.r-base.b)/(base.r+.02));
	float jade = smoothstep(.35,.7,(base.g-base.r)/(base.g+.004));
	vec3 trim = mix(TRIM[a],TRIM[b],who.z);
	vec3 panel = mix(PANEL[a],PANEL[b],who.z);
	vec3 metal = mix(METAL[a],METAL[b],who.z);
	vec3 glow = mix(GLOW[a],GLOW[b],who.z);
	vec3 skin = mix(base*mix(vec3(1.),metal,depth),panel*(base.g/.09),jade);
	skin = mix(skin,trim*(base.r/.63),gold);
	vec2 flow = mix(LINES[a],LINES[b],who.z);
	float line = abs(cloud(place*mix(GRAIN[a],GRAIN[b],who.z)-vec3(0.,TIME*flow.x,0.))-.5);
	float bright = max(lamp.r,max(lamp.g,lamp.b));
	vec3 light = glow*bright*power;
	light += glow*smoothstep(.045,0.,line)*flow.y*(.35+.65*mist)*depth*(1.-gold)*parts.r;
	float fresh = step(high,front);
	light += glow*3.*smoothstep(.35,0.,front-high)*fresh;
	ALBEDO = shown(mix(base,skin,fresh));
	EMISSION = shown(mix(lamp*power,light*flicker(TIME),fresh));
	NORMAL_MAP = texture(relief,UV).rgb;
	AO = parts.r;
	ROUGHNESS = parts.g;
	METALLIC = parts.b;
}
