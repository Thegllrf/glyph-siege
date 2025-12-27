extends RefCounted
## The cinnabar army: one mesh and one material per kind, so that a crowd of one kind draws at once.
## blender/xuan/army.py models them and writes their joints, foes/army.gdshader moves them.

const FORGED := preload("res://foes/army.glb")
const Trooper := preload("res://foes/trooper.gd")
const Crowd := preload("res://foes/crowd.gd")
const Paint := preload("res://bone/paint.gd")
## The lacquer of those with an element. All others wear cinnabar.
const LOOKS := {"金": "metal", "木": "wood", "水": "water", "火": "fire", "土": "earth", "炎": "fire", "森": "wood"}
const CHANNELS := ["sin", "cos", "bob", "idle", "roll", "warn", "strike", "hit", "fall"]
const JOINTS := 20  # As in the shader.
const ROOM := 1.2  # How far a pose reaches beyond the mesh at rest.
const FAR := 0.005  # Beyond the distance where a pixel is this large, in metres, the fine parts are left out.

static var _meshes := {}


static func has(text: String) -> bool:
	return _all().has(text)


## The size of the character is the meta "character", the height of the pivot is "ground".
static func mesh(text: String) -> ArrayMesh:
	return _all()[text]


## The machine on its mount, ready to be hung into a unit.
static func figure(text: String) -> Node3D:
	var mount := Trooper.new()
	mount.name = "Chassis"
	mount.altitude = mesh(text).get_meta(&"ground")
	mount.position.y = mount.altitude
	mount.rotation.x = deg_to_rad(-9.0)
	var body := MeshInstance3D.new()
	body.name = "Armor"
	body.mesh = mesh(text)
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mount.add_child(body)
	return mount


static func _all() -> Dictionary:
	if _meshes.is_empty():
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			var notes: Dictionary = part.get_meta(&"extras")
			var made := _with_far(part.mesh, notes["far"])
			made.surface_set_material(0, _skin(notes))
			_measure(made, notes)
			_meshes[String(part.name)] = made
		crate.free()
		_lacquer()
	return _meshes


static func _measure(made: ArrayMesh, notes: Dictionary) -> void:
	made.set_meta(&"character", Vector2(notes["character"][0], notes["character"][1]))
	made.set_meta(&"ground", notes["ground"])
	made.custom_aabb = made.get_aabb().grow(ROOM)


## The fine parts come last in the mesh, so the view from far away is its beginning.
static func _with_far(source: ArrayMesh, triangles: int) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var whole: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var custom := source.surface_get_format(0) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var made := ArrayMesh.new()
	var from_afar := {FAR: whole.slice(0, triangles * 3)} if triangles * 3 < whole.size() else {}
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], from_afar, custom)
	return made


static func _skin(notes: Dictionary) -> ShaderMaterial:
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://foes/army.gdshader")
	_pose(skin, notes)
	skin.set_shader_parameter(&"ground", notes["ground"])
	return skin


## Tells the shader the joints and the gait.
static func _pose(skin: ShaderMaterial, notes: Dictionary) -> void:
	var hinges := PackedVector4Array()
	var phases := PackedFloat32Array()
	var posed := PackedInt32Array()
	var turns := PackedVector3Array()
	var slides := PackedVector3Array()
	hinges.resize(JOINTS)
	phases.resize(JOINTS)
	posed.resize(JOINTS)
	turns.resize(JOINTS * CHANNELS.size())
	slides.resize(JOINTS * CHANNELS.size())
	var joints: Array = JSON.parse_string(notes["joints"])
	assert(joints.size() <= JOINTS)
	for i in joints.size():
		var joint: Dictionary = joints[i]
		hinges[i] = Vector4(joint["at"][0], joint["at"][1], joint["at"][2], joint["under"])
		phases[i] = joint["phase"]
		posed[i] = int(not joint["poses"].is_empty())
		for channel: String in joint["poses"]:
			var pose: Array = joint["poses"][channel]
			var at := i * CHANNELS.size() + CHANNELS.find(channel)
			turns[at] = Vector3(deg_to_rad(pose[0]), deg_to_rad(pose[1]), deg_to_rad(pose[2]))
			slides[at] = Vector3(pose[3], pose[4], pose[5])
	skin.set_shader_parameter(&"joint", hinges)
	skin.set_shader_parameter(&"phase", phases)
	skin.set_shader_parameter(&"posed", posed)
	skin.set_shader_parameter(&"turns", turns)
	skin.set_shader_parameter(&"slides", slides)
	skin.set_shader_parameter(&"tempo", notes["tempo"])
	skin.set_shader_parameter(&"stride", notes["stride"])
	skin.set_shader_parameter(&"step_height", notes["step"])
	skin.set_shader_parameter(&"flutter", notes["flutter"])
	if Crowd.alone:
		skin.set_shader_parameter(&"crowd", Crowd.sheet())


## The machines of 字骨变形, docs/BONE.md: every model game/bone/foe_*.glb takes the place of the old one of its name.
static func _lacquer() -> void:
	for file in ResourceLoader.list_directory("res://bone"):
		if not file.begins_with("foe_") or file.get_extension() != "glb":
			continue
		var crate: Node = load("res://bone/" + file).instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			_meshes[String(part.name)] = forge(part)
		crate.free()


## One of them, ready for a figure. `look` is a name of bone/paint.gd.
static func forge(part: MeshInstance3D, look := "") -> ArrayMesh:
	var notes: Dictionary = part.get_meta(&"extras")
	var made := _with_far(part.mesh, notes["far"])
	var skin: ShaderMaterial = Paint.skin(look if look else LOOKS.get(String(part.name), "cinnabar"))
	skin.shader = preload("res://bone/army.gdshader")
	_pose(skin, notes)
	skin.set_shader_parameter(&"glance", notes["glance"])
	skin.set_shader_parameter(&"reach", notes["character"][1] * 0.8)
	skin.set_shader_parameter(&"scuff", 0.0)
	made.surface_set_material(0, skin)
	_measure(made, notes)
	return made
