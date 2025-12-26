shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define RIM_SHARE .11
#include "res://scene/stone_light.gdshaderinc"
#include "res://scene/renderer.gdshaderinc"
// Polished obsidian. Gold marks the edge, the river and the core; the lines between the slabs are old
// bronze, so that nothing on the ground is as bright as a figure. The grooves carry the pulses.
#define FIELD 0
#include "res://scene/ground.gdshaderinc"
