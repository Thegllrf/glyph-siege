shader_type spatial;
render_mode unshaded, shadows_disabled;
#include "res://scene/renderer.gdshaderinc"

void fragment() {
	ALBEDO = vec3(1.4, .42, .08);
	ALBEDO = shown(ALBEDO);
}
