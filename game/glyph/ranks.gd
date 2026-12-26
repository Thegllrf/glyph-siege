extends RefCounted
## Finds the machine for a character: foes/army.gd, or the old 口 and 甲 of blender/xuan/ranks.py.
## One mesh with one surface each, in metres, the character centred on the origin.
const FORGED := preload("res://glyph/models/ranks.glb")
const Army := preload("res://foes/army.gd")

static var _meshes := {}


static func has(text: String) -> bool:
	return Army.has(text) or _all().has(text)


## The size of the character is the meta "character". Horns, legs and claws reach beyond it.
static func mesh(text: String) -> ArrayMesh:
	return Army.mesh(text) if Army.has(text) else _all()[text]


## The node that carries it, with altitude, phase and sway like Factory.Hover.
static func mount(text: String) -> Node3D:
	return Army.Trooper.new() if Army.has(text) else preload("res://glyph/factory.gd").Hover.new()


static func _all() -> Dictionary:
	if _meshes.is_empty():
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://glyph/ranks.gdshader")
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			var size: Array = part.get_meta(&"extras")["character"]
			var made: ArrayMesh = part.mesh
			made.surface_set_material(0, skin)
			made.set_meta(&"character", Vector2(size[0], size[1]))
			_meshes[String(part.name)] = made
		crate.free()
	return _meshes
