extends RefCounted
## The shared meshes of 弩, 冲 and 砲, modelled in blender/xuan/foes.py: one surface each, painted like
## the crowd by glyph/ranks.gdshader. The plate with the character faces the camera, the machine
## below it has its origin on the board and drives towards +Z.

const FORGED := preload("res://foes/foes.glb")
const GUARD_RADIUS := 1.5
const GUARD_ARC := 1.05  # Half of it, 60 degrees.

static var _meshes := {}
static var _skins := {}


static func mesh(id: StringName) -> Mesh:
	if _meshes.is_empty():
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			part.mesh.surface_set_material(0, skin(&"hull"))
			_meshes[part.name] = part.mesh
		crate.free()
		_meshes[&"guard"] = _guard()
		var strip := PlaneMesh.new()
		strip.size = Vector2.ONE
		_meshes[&"line"] = strip
	return _meshes[id]


static func skin(id: StringName) -> ShaderMaterial:
	if not _skins.has(id):
		var made := ShaderMaterial.new()
		if id in [&"hull", &"hurt"]:
			made.shader = load("res://glyph/ranks.gdshader")
			made.set_shader_parameter("grounded", 1.0)
			made.set_shader_parameter("tempo", 6.0)
			made.set_shader_parameter("flash", float(id == &"hurt"))
		else:
			made.shader = load("res://foes/%s.gdshader" % id)
		_skins[id] = made
	return _skins[id]


static func piece(id: StringName, material: StringName, host: Node3D) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh(id)
	view.material_override = skin(material)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(view)
	return view


## The ripple in front of the plough after a blocked hit. UV runs along the arc and up.
static func _guard() -> ArrayMesh:
	const STEPS := 14
	var strip := SurfaceTool.new()
	strip.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		var u := float(i) / STEPS
		var turn := lerpf(-GUARD_ARC, GUARD_ARC, u)
		var out := Vector3(sin(turn), 0, cos(turn)) * GUARD_RADIUS
		for v in 2:
			strip.set_uv(Vector2(u, v))
			strip.add_vertex(out * (1.0 + 0.16 * v) + Vector3.UP * (0.05 + 1.15 * v))
	return strip.commit()
