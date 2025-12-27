extends RefCounted
## The two armies of 字骨變形: one shader, one set of colours for each family. docs/BONE.md.

const STROKE := preload("res://bone/stroke.gdshader")
const PART := preload("res://bone/part.gdshader")
const LOOKS := {
	# Ours: 車 馬 炮 象, and the plainer ally 卒.
	"jade": {"face": Color("5cc9a6"), "candy": Color("2a9f84"), "second": Color("3fcbab"), "flank": Color("148f78"), "cut": Color("f0c878"), "light": Color("38ffd6"), "heart": Color("d8fff4"), "power": 1.6, "wear": 0.0, "scuff": 0.3, "trim": 0.62, "dusk": 0.22},
	"ally": {"face": Color("7fcfb2"), "candy": Color("3a9c86"), "second": Color("58b89c"), "flank": Color("1f7a69"), "cut": Color("c9d8c0"), "light": Color("38ffd6"), "heart": Color("d8fff4"), "power": 1.3, "wear": 0.0, "scuff": 0.2, "trim": 0.45, "dusk": 0.22},
	# The enemy. The elements keep the dark flanks and the burning seams of the family.
	"cinnabar": {"face": Color("a3100a"), "candy": Color("2c0304"), "second": Color("6a0a0a"), "flank": Color("1d0405"), "cut": Color("d9764a"), "light": Color("ff5a14"), "heart": Color("ffa83c"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"metal": {"face": Color("d8b45a"), "candy": Color("6a4410"), "second": Color("8a6224"), "flank": Color("2a1a08"), "cut": Color("fff0c0"), "light": Color("ffd24a"), "heart": Color("fff2c0"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"wood": {"face": Color("6f7f1e"), "candy": Color("242c06"), "second": Color("4a3a12"), "flank": Color("161405"), "cut": Color("c8a050"), "light": Color("c8ff3a"), "heart": Color("f0ffb0"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"water": {"face": Color("1f4fb8"), "candy": Color("08123e"), "second": Color("143a86"), "flank": Color("060a20"), "cut": Color("9cc4f0"), "light": Color("4fb4ff"), "heart": Color("d0f0ff"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"fire": {"face": Color("e2560c"), "candy": Color("5a1002"), "second": Color("9a2806"), "flank": Color("240602"), "cut": Color("ffc060"), "light": Color("ffb020"), "heart": Color("fff0b0"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"earth": {"face": Color("8a5632"), "candy": Color("2a1608"), "second": Color("5c3a22"), "flank": Color("170d06"), "cut": Color("d8a878"), "light": Color("ff9a3c"), "heart": Color("ffd8a0"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	# A rare guest: white porcelain and gold, a thing of neither side.
	"rare": {"face": Color("f0e6d0"), "candy": Color("a8885c"), "second": Color("d8b878"), "flank": Color("5a4020"), "cut": Color("ffd670"), "light": Color("ffcf5a"), "heart": Color("fff4d0"), "power": 1.8, "wear": 0.0, "seam": 1.0, "fill": 0.2, "scuff": 0.2, "trim": 0.8, "dusk": 0.3},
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
