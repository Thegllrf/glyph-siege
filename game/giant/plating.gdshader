shader_type spatial;
// The paint of the army on 死 and 將. Their fires grow with `heat` and die down in the rubble.
uniform float heat = 1.0;
uniform float flash = 0.0;
uniform float clock = 0.0;
uniform vec3 ember : source_color = vec3(1.0, .353, .094);
varying vec3 spot;
#include "res://foes/iron.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

void vertex() {
	spot = VERTEX;
}

void fragment() {
	Iron m = iron(spot, COLOR.rgb, UV, dot(NORMAL, VIEW));
	ALBEDO = m.albedo;
	METALLIC = m.metallic;
	ROUGHNESS = m.roughness;
	// The hottest lamps stay pale, the others take the colour of the stage.
	// Above one the heat grows slowly: too much light would turn the strokes yellow, and gold is the player's.
	vec3 fire = mix(light_of(ember), COLOR.rgb, smoothstep(.15, .45, COLOR.g)) * 1.7 * UV.y * min(heat, sqrt(heat)) * (.86 + .14 * sin(clock * 4. - spot.x * 2.2));
	// A blow lights up the outline and the paint, so that the character stays readable under fire.
	float edge = pow(1. - max(0., dot(NORMAL, VIEW)), 2.);
	EMISSION = mix(m.light * min(1., heat), fire, m.lamp) + flash * (vec3(1., .36, .14) * (.03 + .45 * edge) + m.albedo * .5);
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
