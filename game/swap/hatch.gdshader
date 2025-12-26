shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled;
// The open hatch, a dark hole with steps that go down. It lies below every warning on the ground.
// See gate.gdshader for its rim.
#include "res://fx/common.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"

uniform float open = 0.0; // 0 to 1
uniform float reach = 3.0; // Half the size of the quad, in metres.

void fragment() {
	vec2 p = (UV - 0.5) * 2.0 * reach;
	float r = length(p);
	float rim = 1.95 * open;
	if (r > rim || open <= 0.0) discard;
	float a = atan(p.y, p.x);
	float blades = 1.0 - smoothstep(0.02, 0.07, abs(fract(a * 0.95493 + r * 0.42 - open * 1.2) - 0.5) * r);
	float steps = 1.0 - smoothstep(0.02, 0.06, abs(fract(r * 2.2 - open * 2.0) - 0.5));
	ALBEDO = shown(INK * 0.5 + JADE * (0.34 * blades + 0.13 * steps) * smoothstep(0.1, rim, r));
}
