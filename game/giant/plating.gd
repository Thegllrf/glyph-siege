extends RefCounted
## The pieces of the giant 死, the general 將 (blender/xuan/lords.py) and 龍 (dragon.py). Each one is a rigid
## mesh around its own middle, so that it can come apart. It lies on its back (Y is its front) and is stood up by UPRIGHT.

const FORGED := [preload("res://giant/lords.glb"), preload("res://dragon/dragon.glb")]
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
static var _parts := {}


## Built once: {mesh, at, stage (0 for a piece that stays to the end), role, side}, strokes first. A stroke and a plate
## have no role. Limbs (arm, leg, blade) also have the pivot around which they turn, and so have the covers on them.
static func parts(lord := "giant") -> Array[Dictionary]:
	if _parts.is_empty():
		for forged: PackedScene in FORGED:
			_unpack(forged.instantiate())
		_parts.erase("giant")
		_unpack(preload("res://bone/giant.glb").instantiate(), true)
	return _parts[lord]


## `standing`: made upright. It is laid down here, as the others are.
static func _unpack(crate: Node, standing := false) -> void:
	for piece: MeshInstance3D in crate.find_children("*", "MeshInstance3D"):
		var notes: Dictionary = piece.get_meta(&"extras")
		if standing:
			var tool := SurfaceTool.new()
			tool.append_from(piece.mesh, 0, Transform3D(UPRIGHT.inverse(), Vector3.ZERO))
			piece.mesh = tool.commit()
		var part := {"name": String(piece.name), "mesh": piece.mesh, "at": _spot(notes.at), "stage": int(notes.stage), "role": notes.get("role", ""), "side": float(notes.get("side", 0))}
		if notes.has("pivot"):
			part.pivot = _spot(notes.pivot)
		if notes.has("knee"): # Where the piece bends itself, in its own lying space.
			part.knee = UPRIGHT.inverse() * (_spot(notes.knee) - part.at)
		if notes.has("hull"): # How it lies when it has come off, and the points it can rest on.
			part.rest = UPRIGHT.inverse() * _spot(notes.rest)
			part.hull = PackedVector3Array()
			for i in range(0, notes.hull.size(), 3):
				part.hull.append(UPRIGHT.inverse() * _spot(notes.hull.slice(i, i + 3)))
		var owned: Array[Dictionary] = []
		_parts.get_or_add(String(piece.name).get_slice("_", 0), owned).append(part)
	crate.free()


static func _spot(numbers: Array) -> Vector3:
	return Vector3(numbers[0], numbers[1], numbers[2])


## Turns a limb around its joint. Below zero it swings forward and up.
static func bend(piece: MeshInstance3D, part: Dictionary, angle: float, shift := Vector3.ZERO) -> void:
	var turn := Basis(Vector3.RIGHT, angle)
	piece.transform = Transform3D(turn * UPRIGHT, part.pivot + turn * (part.at - part.pivot) + shift)


## The shader turns all below the knee or the elbow. Above zero it goes back.
static func fold(piece: MeshInstance3D, part: Dictionary, angle: float) -> void:
	if part.has("knee"):
		piece.set_instance_shader_parameter(&"own_knee", Vector4(part.knee.y, part.knee.z, angle, 0))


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
