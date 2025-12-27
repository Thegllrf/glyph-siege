extends RefCounted
## The meshes of 卒, modelled in blender/xuan/pawn.py and shared by every wingman: "pawn", "lance" and "flash".

const Cast := preload("res://core/forge/casting.gd")
const Crowd := preload("res://foes/crowd.gd")
const JADE := 6
const PALE := Color("7df2c4")
const FORGED := preload("res://ally/pawn.glb")

static var _skin: ShaderMaterial
static var _meshes := {}
static var _ring: ArrayMesh


static func piece(label: String) -> MeshInstance3D:
	if _meshes.is_empty():
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://ally/pawn.gdshader")
		var crate := FORGED.instantiate()
		for part: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
			_meshes[String(part.name)] = part.mesh
		crate.free()
	var view := MeshInstance3D.new()
	view.mesh = _meshes[label]
	view.material_override = _skin
	Crowd.set_apart(view)
	return view


# Marks the place on the ground, so a friend is told apart from above.
static func ring() -> ArrayMesh:
	if not _ring:
		var cast := Cast.new()
		for i in 4:
			cast.arc(JADE, .60, .64, .035, .01, i*PI/2 + .12, PI/2 - .24, 10)
		_ring = _bake(cast)
	return _ring


static func _bake(cast: Cast) -> ArrayMesh:
	var bench := Node3D.new()
	var mesh: ArrayMesh = cast.bake(bench).mesh
	bench.free()
	return mesh
