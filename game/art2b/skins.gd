extends RefCounted
## The paint of the sample machines: puts the shared shader on what came out of the GLB.
const MACHINE := preload("res://art2b/machine.gdshader")
const MARKS := preload("res://art2b/marks.gdshader")
const LOOK := {
	"chariot": {wear = .60, rusty = .0, grit = 1.5, plates = .95, mud = .34},
	"corpse": {wear = .60, rusty = .82, grit = 1.6, plates = .80, pale = .62},
	"death": {wear = .62, rusty = 1.0, grit = .85, plates = 1.7, mud = .8},
}
static var _done := {}


static func metal(name: String, shader: Shader = MACHINE) -> ShaderMaterial:
	var key := name + shader.resource_path
	if not _done.has(key):
		var skin := ShaderMaterial.new()
		skin.shader = shader
		skin.set_shader_parameter(&"mask", load("res://art2b/%s_mask.png" % name))
		skin.set_shader_parameter(&"tile", preload("res://art2b/tile.png"))
		for value: String in LOOK[name]:
			skin.set_shader_parameter(value, LOOK[name][value])
		_done[key] = skin
	return _done[key]


## 1 only the strokes, 2 only the rest, 0 all.
static func only(what: int) -> void:
	for key: String in _done:
		_done[key].set_shader_parameter(&"only", what)


static func marks() -> ShaderMaterial:
	if not _done.has("marks"):
		var skin := ShaderMaterial.new()
		skin.shader = MARKS
		skin.set_shader_parameter(&"sheet", preload("res://art2b/marks.png"))
		skin.set_shader_parameter(&"tile", preload("res://art2b/tile.png"))
		_done["marks"] = skin
	return _done["marks"]


## On the meshes themselves, so every copy shares them.
static func dress(root: Node, name: String) -> void:
	for part: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in part.mesh.get_surface_count():
			var old := part.mesh.surface_get_material(i)
			if old is ShaderMaterial:
				continue
			if old and old.resource_name == "Marks":
				part.mesh.surface_set_material(i, marks())
			else:
				part.mesh.surface_set_material(i, metal(name))
