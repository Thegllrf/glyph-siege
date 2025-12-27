extends RefCounted
## The two armies of 字骨變形: one shader, one set of colours for each family.

const STROKE := preload("res://art2/stroke.gdshader")
const PART := preload("res://art2/part.gdshader")
const LOOKS := {
	"jade": {"face": Color("86dfc0"), "candy": Color("4cc4a6"), "second": Color("3fcbab"), "flank": Color("148f78"), "cut": Color("f0c878"), "light": Color("38ffd6"), "heart": Color("d8fff4"), "power": 1.6, "wear": 0.0, "scuff": 0.45, "trim": 0.62, "dusk": 0.22},
	"cinnabar": {"face": Color("b8180c"), "candy": Color("3a0506"), "second": Color("6a0a0a"), "flank": Color("1d0405"), "cut": Color("d9764a"), "light": Color("ff5a14"), "heart": Color("ffa83c"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.60, "scuff": 0.7, "trim": 1.0},
}


static func skin(look: String, stroke := false) -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = STROKE if stroke else PART
	made.set_shader_parameter(&"grain", preload("res://scene/grain.png"))
	for key: String in LOOKS[look]:
		made.set_shader_parameter(key, LOOKS[look][key])
	return made


## Two materials for a machine of several parts: one for the strokes, one for all the rest.
static func dress(root: Node, look: String) -> Array[ShaderMaterial]:
	var skins: Array[ShaderMaterial] = [skin(look), skin(look, true)]
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count() if part.mesh else 0:
			part.set_surface_override_material(i, skins[int(part.name.begins_with("Stroke"))])
	return skins


static func lamp(host: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.3
	light.position = at
	host.add_child(light)
