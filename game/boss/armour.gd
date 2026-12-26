extends RefCounted
## The parts of the general 將, each cast as its own rigid mesh so that it can come apart:
## eleven strokes, loose plates, the ring of a chess piece and the flags on its back.
## A part is modelled lying down (Y is its front) and stood up by UPRIGHT.

const Cast := preload("res://core/forge/casting.gd")
const DEPTH := 0.7
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
enum { INK, LACQUER, IRON, GOLD, BRONZE, GLOW, SILK }
const PALETTE := ["0b090d", "5a0f1a", "241d26", "f4b44e", "5d3a22", "ffffff", "c01422"]
## Points in metres on the face of the glyph, then the width of the stroke. The first four are its left half.
const STROKES := [
	[[Vector2(-1.90, 5.25), Vector2(-1.90, 3.70), Vector2(-1.18, 3.70)], 0.38],
	[[Vector2(-2.35, 2.55), Vector2(-1.18, 2.55)], 0.40],
	[[Vector2(-1.80, 2.32), Vector2(-1.88, 1.35), Vector2(-2.26, 0.22)], 0.40],
	[[Vector2(-0.98, 5.50), Vector2(-0.98, 0.18)], 0.44],
	[[Vector2(0.68, 5.55), Vector2(0.18, 4.80), Vector2(-0.52, 4.28)], 0.38],
	[[Vector2(0.62, 4.92), Vector2(2.02, 4.92), Vector2(1.18, 3.74), Vector2(-0.52, 2.98)], 0.38],
	[[Vector2(0.52, 4.44), Vector2(1.06, 4.06)], 0.32],
	[[Vector2(-0.12, 3.98), Vector2(0.42, 3.56)], 0.32],
	[[Vector2(-0.50, 2.34), Vector2(2.36, 2.34)], 0.42],
	[[Vector2(1.60, 3.18), Vector2(1.60, 0.24), Vector2(0.78, 0.24)], 0.44],
	[[Vector2(-0.02, 1.84), Vector2(0.62, 0.94)], 0.40],
]
const LEFT := 4
## Outer plates that come off: stroke, segment, from, to, and the damage stage.
const LOOSE := [
	[3, 0, 0.05, 0.28, 1], [8, 0, 0.05, 0.36, 1], [5, 0, 0.16, 0.84, 1], [2, 1, 0.14, 0.86, 1], [9, 0, 0.52, 0.86, 1], [10, 0, 0.12, 0.88, 1],
	[3, 0, 0.64, 0.95, 2], [8, 0, 0.80, 0.98, 2], [5, 2, 0.20, 0.82, 2], [0, 0, 0.08, 0.80, 2], [4, 1, 0.16, 0.90, 2], [1, 0, 0.08, 0.80, 2],
]
const RING := 3.05
const POLE := 4.3
## Built once: {mesh, at, stage (0 for a stroke)}.
static var _parts: Array[Dictionary] = []
static var _ring: ArrayMesh
static var _flags: Array[ArrayMesh] = []


static func parts() -> Array[Dictionary]:
	if _parts.is_empty():
		for i in STROKES.size():
			_parts.append(_stroke(i))
		for plate in LOOSE:
			_parts.append(_plate(plate))
	return _parts


## One surface per part keeps the general at one draw call per part and pass.
static func _finish(cast: Cast, cloth: Array = []) -> ArrayMesh:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var weave := PackedVector2Array()
	for key: int in cast.tools:
		var made: Array = cast.tools[key].commit_to_arrays()
		points.append_array(made[Mesh.ARRAY_VERTEX])
		normals.append_array(made[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(made[Mesh.ARRAY_VERTEX].size())
		tint.fill(Color(PALETTE[key], 0.0 if key == GLOW else 1.0))
		colors.append_array(tint)
	weave.resize(points.size())
	for corner: Array in cloth:
		points.append(corner[0])
		normals.append(Vector3.UP)
		colors.append(Color(PALETTE[SILK]))
		weave.append(corner[1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = weave
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Local frame of a segment: X along the stroke, Y out of the face.
static func _along(a: Vector2, b: Vector2, center: Vector2) -> Transform3D:
	var axis := (b - a).normalized()
	var mid := (a + b) * 0.5 - center
	return Transform3D(Basis(Vector3(axis.x, 0, -axis.y), Vector3.UP, Vector3(axis.y, 0, axis.x)),
		Vector3(mid.x, 0, -mid.y))


static func _stroke(index: int) -> Dictionary:
	var points: Array = STROKES[index][0]
	var width: float = STROKES[index][1]
	var center := Vector2.ZERO
	for p: Vector2 in points:
		center += p / points.size()
	var cast := Cast.new()
	var top := DEPTH * 0.5
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var length := a.distance_to(b)
		cast.frame = _along(a, b, center)
		# A dark rim behind the stroke sets it off from the board.
		cast.plate(INK, Vector3.DOWN * 0.12, Vector3(length + width * 0.5 + 0.12, DEPTH - 0.2, width + 0.14), width * 0.25, 0.05)
		cast.plate(LACQUER, Vector3.ZERO, Vector3(length + width * 0.4, DEPTH, width), width * 0.2, 0.05)
		for side in [-1, 1]:
			cast.plate(GOLD, Vector3(0, top + 0.05, side * (width * 0.5 - 0.04)), Vector3(length, 0.14, 0.085), 0.0, 0.02)
		cast.plate(GLOW, Vector3.UP * top, Vector3(length + 0.06, 0.06, width * 0.34))
		var count := maxi(1, roundi(length / 0.6))
		for j in count:
			var x := ((j + 0.5) / count - 0.5) * length
			cast.plate(GOLD, Vector3(x, top + 0.07, 0), Vector3(0.10, 0.12, width * 0.96), 0.03, 0.03)
		for tip in [-1, 1]:
			if (tip < 0 and i == 0) or (tip > 0 and i == points.size() - 2):
				cast.plate(BRONZE, Vector3(tip * length * 0.5, 0.02, 0), Vector3(0.2, DEPTH + 0.1, width + 0.1), 0.06, 0.04)
				cast.plate(GOLD, Vector3(tip * (length * 0.5 + 0.08), 0.06, 0), Vector3(0.09, DEPTH + 0.1, width + 0.02), 0.03, 0.03)
	for i in range(1, points.size() - 1):
		var knee: Vector2 = points[i] - center
		cast.frame = Transform3D(Basis.IDENTITY, Vector3(knee.x, 0, -knee.y))
		cast.arc(GOLD, 0.001, width * 0.66, top + 0.15, DEPTH + 0.1, PI / 8, TAU, 8)
		cast.arc(INK, 0.001, width * 0.5, top + 0.18, 0.06, PI / 8, TAU, 8)
		cast.arc(GLOW, 0.001, width * 0.26, top + 0.21, 0.06, PI / 8, TAU, 8)
	return {"mesh": _finish(cast), "at": Vector3(center.x, center.y, 0), "stage": 0}


static func _plate(data: Array) -> Dictionary:
	var points: Array = STROKES[data[0]][0]
	var width: float = STROKES[data[0]][1] + 0.08
	var a: Vector2 = points[data[1]]
	var b: Vector2 = points[data[1] + 1]
	var from := a.lerp(b, data[2])
	var to := a.lerp(b, data[3])
	var center := (from + to) * 0.5
	var length := from.distance_to(to)
	var cast := Cast.new()
	cast.frame = _along(from, to, center)
	cast.plate(BRONZE, Vector3.DOWN * 0.03, Vector3(length - 0.06, 0.18, width - 0.06), 0.12, 0.03)
	cast.plate(GOLD, Vector3.UP * 0.07, Vector3(length, 0.14, width), 0.13, 0.06)
	cast.plate(LACQUER, Vector3.UP * 0.13, Vector3(length - 0.3, 0.05, 0.09), 0.02, 0.01)
	for side in [-1, 1]:
		cast.plate(BRONZE, Vector3(side * (length * 0.5 - 0.11), 0.13, 0), Vector3(0.05, 0.05, width - 0.14), 0.01, 0.01)
	return {"mesh": _finish(cast), "at": Vector3(center.x, center.y, DEPTH * 0.5 + 0.2), "stage": data[4]}


## The rim of a chess piece, which stands behind the character.
static func ring() -> ArrayMesh:
	if not _ring:
		var cast := Cast.new()
		cast.arc(INK, RING - 0.20, RING + 0.20, 0.06, 0.26, 0, TAU, 56)
		cast.arc(BRONZE, RING + 0.17, RING + 0.26, 0.14, 0.36, 0, TAU, 56)
		cast.arc(BRONZE, RING - 0.25, RING - 0.18, 0.12, 0.32, 0, TAU, 56)
		cast.arc(GLOW, RING - 0.03, RING + 0.03, 0.09, 0.05, 0, TAU, 56)
		for i in 8:
			cast.frame = Transform3D(Basis(Vector3.UP, i * PI / 4), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, RING))
			cast.plate(BRONZE, Vector3.UP * 0.04, Vector3(0.52, 0.44, 0.62), 0.12, 0.05)
			cast.plate(GOLD, Vector3.UP * 0.28, Vector3(0.3, 0.06, 0.4), 0.08, 0.02)
		_ring = _finish(cast)
	return _ring


## A pennant on a spear, planted at the origin. Side is where the cloth flies to.
static func flag(side: int) -> ArrayMesh:
	if _flags.is_empty():
		for way in [-1, 1]:
			_flags.append(_pennant(way))
	return _flags[0 if side < 0 else 1]


static func _pennant(side: int) -> ArrayMesh:
	var cast := Cast.new()
	cast.plate(BRONZE, Vector3(0, 0, -POLE * 0.5), Vector3(0.09, 0.09, POLE), 0.02, 0.02)
	cast.plate(GOLD, Vector3(0, 0, -POLE), Vector3(0.24, 0.12, 0.16), 0.05, 0.03)
	cast.plate(GOLD, Vector3(0, 0, -POLE - 0.27), Vector3(0.15, 0.09, 0.42), 0.074, 0.02)
	var cloth := []
	var steps := 7
	var corner := func(u: float, v: float) -> Array:
		var tall := lerpf(1.75, 0.04, u)
		return [Vector3(side * (0.04 + u * 2.1), 0, -POLE + 1.05 + (v - 0.5) * tall - u * 0.25), Vector2(u, 1.0 + v)]
	for i in steps:
		var u := float(i) / steps
		var w := float(i + 1) / steps
		for spot: Vector2 in [Vector2(u, 0), Vector2(w, 0), Vector2(w, 1), Vector2(u, 0), Vector2(w, 1), Vector2(u, 1)]:
			cloth.append(corner.call(spot.x, spot.y))
	return _finish(cast, cloth)
