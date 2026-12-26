shader_type spatial;
// The paint of the army on the links of the dragon. Each link has its own fire:
// INSTANCE_CUSTOM = (heat, flash, phase, how much of a target it is).
uniform float clock = 0.0;
uniform float heat = 1.0;
uniform vec3 ember : source_color = vec3(1.0, .353, .094);
varying vec3 spot;
varying flat vec4 own;
#include "res://foes/iron.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

void vertex() {
	spot = VERTEX;
	own = INSTANCE_CUSTOM;
}

void fragment() {
	Iron m = iron(spot + own.z, COLOR.rgb, UV, dot(NORMAL, VIEW));
	ALBEDO = m.albedo;
	// Worn steel: many small plates that mirror the moon would sparkle.
	METALLIC = m.metallic * .5;
	ROUGHNESS = min(1., m.roughness + .25);
	// The fire runs from the head to the tail.
	float pulse = .80 + .20 * sin(clock * 5. - own.z);
	vec3 fire = mix(light_of(ember), COLOR.rgb, smoothstep(.15, .45, COLOR.g)) * 1.7 * UV.y * min(own.x * heat, sqrt(own.x * heat)) * pulse;
	float edge = pow(1. - max(0., dot(NORMAL, VIEW)), 2.);
	float beat = own.w * (.55 + .45 * sin(clock * 9.));
	EMISSION = mix(m.light * min(1., own.x), fire, m.lamp) + vec3(1., .36, .14) * ((own.y * .45 + beat * 1.2) * edge + own.y * .03 + beat * .10) + m.albedo * own.y * .5;
	ALBEDO = shown(ALBEDO);
	EMISSION = shown(EMISSION);
}
