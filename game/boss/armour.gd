extends RefCounted
## The parts of the general 將, each cast as its own rigid mesh so that it can come apart:
## eleven strokes, loose plates, the ring of a chess piece and the flags on its back.
## A part is modelled lying down (Y is its front) and stood up by UPRIGHT.

const Cast := preload("res://core/forge/casting.gd")
const Smith := preload("res://foes/smith.gd")
const DEPTH := 0.7
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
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


## A jig in which the XY plane of the glyph lies down around `center`.
static func _lying(center: Vector2) -> Transform3D:
	var down := UPRIGHT.inverse()
	return Transform3D(down, down * -Vector3(center.x, center.y, 0))


static func _stroke(index: int) -> Dictionary:
	var points: Array = STROKES[index][0]
	var width: float = STROKES[index][1]
	var center := Vector2.ZERO
	for p: Vector2 in points:
		center += p / points.size()
	var cast := Cast.new()
	var top := DEPTH * 0.5
	cast.frame = _lying(center)
	# A black rim behind the stroke sets it off from the disc.
	Smith.ribbon(cast, Smith.LACQUER, Smith.EDGE, points, points.map(func(_p: Vector2) -> float: return width * 0.76), top - 0.16, DEPTH - 0.1, 0.05, 0.7, 0.0, true)
	Smith.stroke(cast, points, width, top, DEPTH - 0.2, false, 3.4, Smith.BLOOD)
	# Aged gold only holds the ends and the knees.
	for end in [0, points.size() - 1]:
		var a: Vector2 = points[end]
		var b: Vector2 = points[1] if end == 0 else points[-2]
		var way := (b - a).normalized()
		if a.distance_to(b) > width * 2.4:
			Smith.ribbon(cast, Smith.TRIM, Smith.GOLD, [a + way * width * 0.30, a + way * width * 0.72], [width * 0.64, width * 0.64], top + 0.24, DEPTH + 0.1, 0.05)
	for i in range(1, points.size() - 1):
		var knee: Vector2 = points[i] - center
		cast.frame = Transform3D(Basis.IDENTITY, Vector3(knee.x, 0, -knee.y))
		cast.arc(Smith.GOLD, width * 0.44, width * 0.62, top + 0.25, DEPTH, PI / 8, TAU, 8)
		cast.arc(Smith.LACQUER, 0.001, width * 0.46, top + 0.22, 0.1, PI / 8, TAU, 8)
		cast.arc(Smith.SEAM, 0.001, width * 0.2, top + 0.25, 0.06, PI / 8, TAU, 8)
	return {"mesh": Smith.finish(cast), "at": Vector3(center.x, center.y, 0), "stage": 0}


static func _plate(data: Array) -> Dictionary:
	var points: Array = STROKES[data[0]][0]
	var width: float = STROKES[data[0]][1]
	var a: Vector2 = points[data[1]]
	var b: Vector2 = points[data[1] + 1]
	var from := a.lerp(b, data[2])
	var to := a.lerp(b, data[3])
	var center := (from + to) * 0.5
	var cast := Cast.new()
	cast.frame = _lying(center)
	Smith.ribbon(cast, Smith.IRON, Smith.GOLD, [from, to], [width * 0.62, width * 0.62], 0.04, 0.16, 0.04, 0.7, 0.0, true)
	Smith.ribbon(cast, Smith.BLOOD, Smith.GLINT, [from, to], [width * 0.48, width * 0.48], 0.09, 0.06, 0.03, 0.7, 0.09)
	return {"mesh": Smith.finish(cast), "at": Vector3(center.x, center.y, DEPTH * 0.5 + 0.2), "stage": data[4]}


## The rim of a chess piece, which stands behind the character.
static func ring() -> ArrayMesh:
	if not _ring:
		var cast := Cast.new()
		cast.arc(Smith.LACQUER, RING - 0.20, RING + 0.20, 0.06, 0.26, 0, TAU, 40)
		cast.arc(Smith.IRON, RING + 0.15, RING + 0.26, 0.14, 0.36, 0, TAU, 40)
		cast.arc(Smith.TRIM, RING - 0.25, RING - 0.18, 0.12, 0.32, 0, TAU, 40)
		cast.arc(Smith.SEAM, RING - 0.03, RING + 0.03, 0.09, 0.05, 0, TAU, 40)
		for i in 8:
			cast.frame = Transform3D(Basis(Vector3.UP, i * PI / 4), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, RING))
			Smith.plate(cast, Smith.IRON, Smith.EDGE, Vector3.UP * 0.04, Vector3(0.62, 0.44, 0.62), 0.16, 0.06)
			Smith.plate(cast, Smith.LACQUER, Smith.GOLD, Vector3.UP * 0.28, Vector3(0.34, 0.08, 0.4), 0.10, 0.03)
			Smith.spike(cast, Smith.IRON, Smith.EDGE, Vector3(0, 0, 0.24), Vector3(0, 0, 0.72), 0.17)
		_ring = Smith.finish(cast)
	return _ring


## A pennant on a spear, planted at the origin. Side is where the cloth flies to.
static func flag(side: int) -> ArrayMesh:
	if _flags.is_empty():
		for way in [-1, 1]:
			_flags.append(_pennant(way))
	return _flags[0 if side < 0 else 1]


static func _pennant(side: int) -> ArrayMesh:
	var cast := Cast.new()
	cast.plate(Smith.TRIM, Vector3(0, 0, -POLE * 0.5), Vector3(0.09, 0.09, POLE), 0.02, 0.02)
	cast.plate(Smith.GOLD, Vector3(0, 0, -POLE), Vector3(0.24, 0.12, 0.16), 0.05, 0.03)
	cast.plate(Smith.GOLD, Vector3(0, 0, -POLE - 0.27), Vector3(0.15, 0.09, 0.42), 0.074, 0.02)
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
	return Smith.finish(cast, cloth)
