extends RefCounted
## The two armies of 字骨變形: one shader, one set of colours for each family. docs/BONE.md.

const STROKE := preload("res://bone/stroke.gdshader")
const PART := preload("res://bone/part.gdshader")
const LOOKS := {
	# Ours: 車 馬 炮 象, and the plainer ally 卒.
	"jade": {"face": Color("5cc9a6"), "candy": Color("2a9f84"), "second": Color("3fcbab"), "flank": Color("148f78"), "cut": Color("f0c878"), "light": Color("38ffd6"), "heart": Color("8cffe6"), "power": 1.6, "wear": 0.0, "scuff": 0.3, "trim": 0.62, "dusk": 0.22},
	"ally": {"face": Color("7fcfb2"), "candy": Color("3a9c86"), "second": Color("58b89c"), "flank": Color("1f7a69"), "cut": Color("c9d8c0"), "light": Color("38ffd6"), "heart": Color("8cffe6"), "power": 1.3, "wear": 0.0, "scuff": 0.2, "trim": 0.45, "dusk": 0.22},
	# The enemy. Every element has its own lacquer, and the cinnabar of the family behind the seam of each plate.
	"cinnabar": {"face": Color("a3100a"), "candy": Color("2c0304"), "second": Color("6a0a0a"), "flank": Color("3c0a08"), "cut": Color("d9764a"), "light": Color("ff5a14"), "heart": Color("ff9a2c"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"metal": {"face": Color("b87406"), "candy": Color("4a2402"), "second": Color("8c140a"), "flank": Color("3c1408"), "cut": Color("ffe9a8"), "light": Color("ffd428"), "heart": Color("ffe070"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0, "coat": 0.6},
	"wood": {"face": Color("4a7a16"), "candy": Color("1c2604"), "second": Color("8c140a"), "flank": Color("2c1408"), "cut": Color("c8a050"), "light": Color("9cf02a"), "heart": Color("c4ff38"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"water": {"face": Color("1c4cbc"), "candy": Color("060f3a"), "second": Color("8c140a"), "flank": Color("1c1030"), "cut": Color("9cc4f0"), "light": Color("4fb4ff"), "heart": Color("8cc6ff"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"fire": {"face": Color("e2560c"), "candy": Color("5a1002"), "second": Color("8c140a"), "flank": Color("420c04"), "cut": Color("ffc060"), "light": Color("ff7a14"), "heart": Color("ffb02a"), "power": 2.0, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0},
	"earth": {"face": Color("ded25a"), "candy": Color("6a6424"), "second": Color("7a5a1c"), "flank": Color("6a5a24"), "cut": Color("f6eab8"), "light": Color("ecd070"), "heart": Color("f6e296"), "power": 1.5, "wear": 0.45, "seam": 1.0, "fill": 0.54, "scuff": 0.3, "trim": 1.0, "coat": 0.6},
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


## The gold lines and the light of a dressed machine take the colour of an element, `amount` from 0 to 1. Its lacquer
## stays: ours is jade, whatever it has learned. `blend` leads on to a second element.
static func tint(skin: ShaderMaterial, look: String, element: String, next: String, blend: float, amount: float) -> void:
	for key: String in ["cut", "light", "heart"]:
		skin.set_shader_parameter(key, LOOKS[look][key].lerp(LOOKS[element][key].lerp(LOOKS[next][key], blend), amount))


static func lamp(host: Node3D, at: Vector3, tint: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.light_energy = energy
	light.omni_range = reach
	light.light_specular = 0.3
	light.position = at
	host.add_child(light)
