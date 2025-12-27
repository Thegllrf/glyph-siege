extends RefCounted
## What 弩, 冲 and 砲 shoot and show besides their machine: bolt, shell and its splinters from
## blender/bone/guns.py, the line of the aim and the ripple of the ram's guard. The machines are in foes/army.gd.

const FORGED := preload("res://bone/shots.glb")
const Army := preload("res://foes/army.gd")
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
		if id == &"hull":
			_skins[id] = preload("res://bone/paint.gd").skin("cinnabar")
			_skins[id].set_shader_parameter(&"power", 3.2) # A shot has to be seen before everything else.
			_skins[id].set_shader_parameter(&"reach", 0.4)
		else:
			_skins[id] = ShaderMaterial.new()
			_skins[id].shader = load("res://foes/%s.gdshader" % id)
	return _skins[id]


static func piece(id: StringName, material: StringName, host: Node3D) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh(id)
	view.material_override = skin(material)
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	host.add_child(view)
	return view


## Tells the mount whose machine it carries. It looks for its unit two steps up, where the crowd has it, but 弩, 冲 and
## 砲 hold their mount themselves. Without this they only walk on the spot: no birth, no strike, no fall.
static func board(mount: Army.Trooper, unit: Node3D) -> void:
	mount._unit = unit
	mount._born = 0.0
	mount.act.w = -1.0
	mount.gait.y = unit.heading
	mount._tell()


## Where a machine looks that heads there: it only glances, because its character has to stay readable.
static func glance(text: String, heading: float) -> float:
	return Army.mesh(text).surface_get_material(0).get_shader_parameter(&"glance") * sin(heading)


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
