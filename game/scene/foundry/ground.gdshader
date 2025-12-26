shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define RIM_SHARE .11
#include "res://scene/stone_light.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"
// Plates of cast iron over the furnace. The lines are those of core/ground.gdshader.
#define FIELD 2
#include "res://scene/ground.gdshaderinc"
