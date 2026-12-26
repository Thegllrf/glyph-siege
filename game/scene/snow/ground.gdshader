shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define RIM_SHARE .11
#include "res://scene/stone_light.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"
// Slate under the wind, with a frozen river. The lines are those of core/ground.gdshader.
#define FIELD 1
#include "res://scene/ground.gdshaderinc"
