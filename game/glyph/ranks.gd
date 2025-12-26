extends RefCounted
## The cinnabar army: small war machines that carry their character. blender/xuan/ranks.py models them,
## one mesh with one surface each, in metres, the character centred on the origin.
const FORGED := preload("res://glyph/models/ranks.glb")

static var _meshes := {}


static func has(text: String) -> bool:
	return _all().has(text)


## The size of the character is the meta "character". Horns, legs and claws reach beyond it.
static func mesh(text: String) -> ArrayMesh:
	return _all()[text]


static func _all() -> Dictionary:
	if _meshes.is_empty():
		var skin := ShaderMaterial.new()
		skin.shader = preload("res://glyph/ranks.gdshader")
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			var made: ArrayMesh = part.mesh
			var size: Array = part.get_meta(&"extras")["character"]
			made.surface_set_material(0, skin)
			made.set_meta(&"character", Vector2(size[0], size[1]))
			_meshes[String(part.name)] = made
		crate.free()
	return _meshes
