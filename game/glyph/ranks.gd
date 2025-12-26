extends RefCounted
## The cinnabar army: small war machines that carry their character. blender/xuan/ranks.py models them,
## one mesh with one surface each, in metres, the character centred on the origin.
const FORGED := preload("res://glyph/models/ranks.glb")
const Army := preload("res://foes/army.gd")
## Headlamp colour for each five-element machine (kept in sync with GOLD..EARTH in blender/xuan/ranks.py).
const LAMPS := {
	"金": Color("FFE448"),
	"木": Color("10E040"),
	"水": Color("1080FF"),
	"火": Color("FF1218"),
	"土": Color("C4842E"),
	"炎": Color("FF1218"),
	"森": Color("10E040"),
}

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
			var key := String(part.name)
			var size: Array = part.get_meta(&"extras")["character"]
			var made: ArrayMesh = _tint_lamp(part.mesh, size[1] * 0.5, LAMPS[key]) if LAMPS.has(key) else part.mesh
			made.surface_set_material(0, skin)
			made.set_meta(&"character", Vector2(size[0], size[1]))
			_meshes[key] = made
		crate.free()
	return _meshes


static func _tint_lamp(source: ArrayMesh, above: float, tint: Color) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var painted := tint.srgb_to_linear()
	for i in verts.size():
		if uvs[i].y > 0.9 and verts[i].y > above:
			colors[i] = painted
	arrays[Mesh.ARRAY_COLOR] = colors
	var rebuilt := ArrayMesh.new()
	rebuilt.add_surface_from_arrays(source.surface_get_primitive_type(0), arrays)
	return rebuilt
