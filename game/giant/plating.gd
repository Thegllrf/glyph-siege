extends RefCounted
## The strokes of the giant 死, each cast as its own rigid part so that it can
## come apart. A part is modelled lying down (Y is its front) and stood up by UPRIGHT.

const Cast := preload("res://core/forge/casting.gd")
const CORE := 1
const SLAB := 2
const CREST := 0
const EDGE := 3
const RIVET := 4
const SEAM := 7
const DEPTH := 0.62
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
## Points in metres on the face of the glyph, then the width of the stroke.
const STROKES := [
	[[Vector2(-2.12, 4.18), Vector2(-0.02, 4.18)], 0.64],
	[[Vector2(0.02, 4.18), Vector2(2.12, 4.18)], 0.64],
	[[Vector2(-0.72, 3.80), Vector2(-1.12, 2.98), Vector2(-2.00, 2.20)], 0.46],
	[[Vector2(-0.95, 2.98), Vector2(0.10, 2.98)], 0.46],
	[[Vector2(0.10, 2.98), Vector2(-0.38, 1.62)], 0.50],
	[[Vector2(-0.38, 1.62), Vector2(-1.78, 0.32)], 0.56],
	[[Vector2(-1.22, 2.14), Vector2(-0.70, 1.62)], 0.40],
	[[Vector2(2.02, 3.06), Vector2(1.02, 2.18)], 0.48],
	[[Vector2(0.86, 3.66), Vector2(0.86, 1.76)], 0.58],
	[[Vector2(0.86, 1.76), Vector2(0.86, 0.34), Vector2(2.02, 0.34)], 0.58],
	[[Vector2(2.02, 0.34), Vector2(2.12, 1.10)], 0.46],
]
## Outer plates that come off: stroke, segment, from, to, and the damage stage.
const LOOSE := [
	[0, 0, 0.16, 0.62, 1], [8, 0, 0.10, 0.52, 1], [5, 0, 0.40, 0.88, 1],
	[1, 0, 0.36, 0.84, 2], [4, 0, 0.16, 0.80, 2], [9, 0, 0.10, 0.74, 2], [2, 1, 0.20, 0.86, 2],
]
## Built once: {mesh, at, stage (0 for a stroke)}.
static var _parts: Array[Dictionary] = []


static func parts() -> Array[Dictionary]:
	if _parts.is_empty():
		for i in STROKES.size():
			_parts.append(_stroke(i))
		for plate in LOOSE:
			_parts.append(_plate(plate))
	return _parts


## One surface per part keeps the giant at one draw call per part and pass.
static func _finish(cast: Cast, at: Vector3, stage: int) -> Dictionary:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for key: int in cast.tools:
		var made: Array = cast.tools[key].commit_to_arrays()
		points.append_array(made[Mesh.ARRAY_VERTEX])
		normals.append_array(made[Mesh.ARRAY_NORMAL])
		var tint := PackedColorArray()
		tint.resize(made[Mesh.ARRAY_VERTEX].size())
		tint.fill(Color(Cast.PALETTE[key], 0.0 if key == SEAM else 1.0))
		colors.append_array(tint)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return {"mesh": mesh, "at": at, "stage": stage}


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
	for i in points.size() - 1:
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var length := a.distance_to(b)
		cast.frame = _along(a, b, center)
		cast.plate(CORE, Vector3.ZERO, Vector3(length + width * 0.5, DEPTH, width), width * 0.2, 0.05)
		for side in [-1, 1]:
			cast.plate(EDGE, Vector3(0, DEPTH * 0.5 + 0.03, side * width * 0.5), Vector3(length, 0.12, 0.075), 0.0, 0.02)
		cast.plate(SEAM, Vector3.UP * DEPTH * 0.5, Vector3(length - 0.12, 0.06, width * 0.5))
		var from := 0.0
		for loose in LOOSE:
			if loose[0] == index and loose[1] == i:
				_slabs(cast, length, width, from, loose[2])
				_cracks(cast, length, width, loose[2], loose[3])
				from = loose[3]
		_slabs(cast, length, width, from, 1.0)
	for i in range(1, points.size() - 1):
		var knee: Vector2 = points[i] - center
		cast.frame = Transform3D(Basis.IDENTITY, Vector3(knee.x, 0, -knee.y))
		cast.arc(SLAB, 0.001, width * 0.62, DEPTH * 0.5 + 0.17, DEPTH + 0.2, PI / 8, TAU, 8)
		cast.arc(SEAM, width * 0.24, width * 0.38, DEPTH * 0.5 + 0.2, 0.05, PI / 8, TAU, 8)
	return _finish(cast, Vector3(center.x, center.y, 0), 0)


## Fixed armour. The gaps between the slabs let the seam show.
static func _slabs(cast: Cast, length: float, width: float, from: float, to: float) -> void:
	var span := (to - from) * length
	if span < 0.12:
		return
	var count := maxi(1, roundi(span / 0.62))
	var step := span / count
	for i in count:
		var x := from * length - length * 0.5 + (i + 0.5) * step
		cast.plate(SLAB, Vector3(x, DEPTH * 0.5 + 0.05, 0), Vector3(step - 0.11, 0.14, width * 0.84), 0.07, 0.035)
		cast.plate(CREST, Vector3(x, DEPTH * 0.5 + 0.13, 0), Vector3(step - 0.24, 0.05, width * 0.56), 0.05, 0.02)


## Bare core under a loose plate: dark fragments over the glowing seam.
static func _cracks(cast: Cast, length: float, width: float, from: float, to: float) -> void:
	var frame := cast.frame
	var span := (to - from) * length
	var start := from * length - length * 0.5
	for i in 6:
		var spot := Vector3(start + span * (0.12 + 0.152 * i), DEPTH * 0.5 + 0.035, (0.17 if i % 2 else -0.17) * width)
		cast.frame = frame * Transform3D(Basis(Vector3.UP, sin(i * 2.4) * 0.5), spot)
		cast.plate(CREST, Vector3.ZERO, Vector3(span * 0.21, 0.07, width * 0.5), 0.05, 0.02)
	cast.frame = frame


static func _plate(data: Array) -> Dictionary:
	var points: Array = STROKES[data[0]][0]
	var width: float = STROKES[data[0]][1] + 0.16
	var a: Vector2 = points[data[1]]
	var b: Vector2 = points[data[1] + 1]
	var from := a.lerp(b, data[2])
	var to := a.lerp(b, data[3])
	var center := (from + to) * 0.5
	var length := from.distance_to(to)
	var cast := Cast.new()
	cast.frame = _along(from, to, center)
	cast.plate(SLAB, Vector3.ZERO, Vector3(length, 0.2, width), 0.13, 0.05)
	cast.plate(EDGE, Vector3.UP * 0.09, Vector3(length - 0.16, 0.05, width - 0.16), 0.1, 0.02)
	cast.plate(CREST, Vector3.UP * 0.11, Vector3(length - 0.24, 0.06, width - 0.24), 0.08, 0.02)
	for side in [-1, 1]:
		cast.plate(RIVET, Vector3(side * (length * 0.5 - 0.2), 0.15, 0), Vector3(0.11, 0.06, 0.11), 0.03, 0.02)
	return _finish(cast, Vector3(center.x, center.y, DEPTH * 0.5 + 0.17), data[4])
