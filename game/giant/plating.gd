extends RefCounted
## The pieces of the giant 死, the general 將 and the dragon 龍 (blender/bone). Each one is a rigid
## mesh around its own middle, so that it can come apart. It lies on its back (Y is its front) and is stood up by UPRIGHT.

const FORGED := [preload("res://bone/giant.glb"), preload("res://bone/general.glb"), preload("res://bone/dragon.glb")]
const KNEES := 12 # Rows in bone/machine.gdshaderinc.
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
static var _parts := {}


## Built once: {mesh, at, stage (0 for a piece that stays to the end), role, side}, strokes first. A stroke and a plate
## have no role. Limbs (arm, leg, blade) also have the pivot around which they turn, and so have the covers on them.
static func parts(lord := "giant") -> Array[Dictionary]:
	if _parts.is_empty():
		for forged: PackedScene in FORGED:
			_unpack(forged.instantiate())
	return _parts[lord]


## They are made upright and laid down here.
static func _unpack(crate: Node) -> void:
	var knees := 0
	for piece: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
		var notes: Dictionary = piece.get_meta(&"extras")
		var tool := SurfaceTool.new()
		tool.append_from(piece.mesh, 0, Transform3D(UPRIGHT.inverse(), Vector3.ZERO))
		piece.mesh = tool.commit()
		var part := {"name": String(piece.name), "mesh": piece.mesh, "at": _spot(notes.at), "stage": int(notes.stage), "role": notes.get("role", ""), "side": float(notes.get("side", 0))}
		if notes.has("pivot"):
			part.pivot = _spot(notes.pivot)
		if notes.has("knee"): # Where the piece bends itself, in its own lying space.
			part.knee = UPRIGHT.inverse() * (_spot(notes.knee) - part.at)
			part.row = knees
			part.mesh = _numbered(piece.mesh, knees)
			knees += 1
		if notes.has("hull"): # How it lies when it has come off, and the points it can rest on.
			part.rest = UPRIGHT.inverse() * _spot(notes.rest)
			part.hull = PackedVector3Array()
			for i in range(0, notes.hull.size(), 3):
				part.hull.append(UPRIGHT.inverse() * _spot(notes.hull.slice(i, i + 3)))
		var owned: Array[Dictionary] = []
		_parts.get_or_add(String(piece.name).get_slice("_", 0), owned).append(part)
	assert(knees <= KNEES)
	crate.free()


## Writes into the colour of all below the knee which row of the table bends it.
static func _numbered(mesh: ArrayMesh, row: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var paint: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	for i in paint.size():
		if paint[i].a < 0.5:
			paint[i].a = row / 32.0
	arrays[Mesh.ARRAY_COLOR] = paint
	var made := ArrayMesh.new()
	made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return made


static func _spot(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


## Turns a limb around its joint. Below zero it swings forward and up.
static func bend(piece: MeshInstance3D, part: Dictionary, angle: float, shift := Vector3.ZERO) -> void:
	var turn := Basis(Vector3.RIGHT, angle)
	piece.transform = Transform3D(turn * UPRIGHT, part.pivot + turn * (part.at - part.pivot) + shift)


## The shader turns all below the knee or the elbow. Above zero it goes back. All pieces of a machine share one
## material, so its knees are rows of one table there.
static func fold(piece: MeshInstance3D, part: Dictionary, angle: float) -> void:
	if part.has("knee"):
		var skin: ShaderMaterial = piece.material_override
		var kept: Variant = skin.get_shader_parameter(&"knees")
		var knees: PackedVector4Array = kept if kept else PackedVector4Array()
		knees.resize(KNEES)
		knees[part.row] = Vector4(part.knee.y, part.knee.z, angle, 0)
		skin.set_shader_parameter(&"knees", knees)


## Arms and legs of a walk: a foot is lifted while the body rocks to the other side. `raise` is the angle of the arms,
## `chop` that of an arm with a weapon, above zero it comes down in front. `gate` moves both sides apart.
static func march(limbs: Dictionary, stride: float, gait: float, raise: float, chop := 0.0, gate := 0.0) -> void:
	for piece: MeshInstance3D in limbs:
		var part: Dictionary = limbs[piece]
		var way: float = cos(stride) * part.side * gait
		var shift: Vector3 = Vector3.RIGHT * part.side * gate
		match part.role:
			"leg":
				fold(piece, part, (0.06 + 0.28 * maxf(0.0, sin(stride) * part.side)) * gait)
				bend(piece, part, 0.26 * way, shift + Vector3.UP * 0.22 * maxf(0.0, sin(stride) * part.side) * gait)
			"arm":
				fold(piece, part, -0.22 + 0.25 * way + 0.35 * raise)
				bend(piece, part, raise - 0.20 * way, shift)
			"blade":
				bend(piece, part, chop - 0.08 * way, shift)
