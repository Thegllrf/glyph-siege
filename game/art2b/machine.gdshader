shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Painted steel, one shader for every machine. The mesh brings the paint (COLOR.rgb in sRGB) and the kind of
// surface (COLOR.a: 0 paint, 1/3 steel, 2/3 rubber, 1 light); its mask brings occlusion, worn edges and corners.
// The chips themselves are cut out of the shared tile at full sharpness, so a 1024 mask is enough for a close view.
#include "res://scene/renderer.gdshaderinc"
#include "res://art2b/paint.gdshaderinc"

void vertex() {
	extra = UV2.y;
	spot = VERTEX;
	face = NORMAL;
	high = (MODEL_MATRIX * vec4(VERTEX, 1.)).y;
}

void fragment() {
	if (only > 0 && (extra > .5) != (only > 1)) { discard; }
	Metal m = metal(UV, COLOR, clamp(dot(NORMAL, VIEW), 0., 1.));
	NORMAL = raised(NORMAL, VERTEX, m.relief);
	ALBEDO = shown(m.albedo);
	ROUGHNESS = m.rough;
	METALLIC = m.metal;
	SPECULAR = .5;
	AO = m.ao;
	AO_LIGHT_AFFECT = .55;
	EMISSION = shown(m.light);
}
