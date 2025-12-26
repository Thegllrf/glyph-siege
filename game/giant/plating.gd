extends RefCounted
## The strokes of the giant 死, each cast as its own rigid part so that it can
## come apart. A part is modelled lying down (Y is its front) and stood up by UPRIGHT.

const Cast := preload("res://core/forge/casting.gd")
const Smith := preload("res://foes/smith.gd")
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
## Horns and claws: stroke, foot, tip and radius, in the metres of the glyph.
const SPIKES := [
	[0, Vector3(-2.02, 4.36, 0), Vector3(-2.50, 4.98, 0.10), 0.20], [0, Vector3(-1.46, 4.44, 0), Vector3(-1.62, 4.86, 0.06), 0.14],
	[1, Vector3(2.02, 4.36, 0), Vector3(2.50, 4.98, 0.10), 0.20], [1, Vector3(1.46, 4.44, 0), Vector3(1.62, 4.86, 0.06), 0.14],
	[5, Vector3(-1.66, 0.36, 0.1), Vector3(-2.16, 0.06, 0.34), 0.19], [2, Vector3(-1.90, 2.24, 0.1), Vector3(-2.34, 1.94, 0.24), 0.15],
	[10, Vector3(2.10, 1.0, 0), Vector3(2.24, 1.62, 0.12), 0.18],
]
const EYE := Vector2(0.0, 4.18)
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
	# A black rim behind the stroke keeps it apart from the board.
	Smith.ribbon(cast, Smith.LACQUER, Smith.EDGE, points, points.map(func(_p: Vector2) -> float: return width * 0.72), top - 0.18, DEPTH - 0.1, 0.06, 0.7, 0.0, true)
	Smith.stroke(cast, points, width, top - 0.04, DEPTH - 0.2, false, 2.4)
	for spike: Array in SPIKES:
		if spike[0] == index:
			Smith.spike(cast, Smith.IRON, Smith.EDGE, spike[1], spike[2], spike[3])
	if index == 0:
		cast.frame = Transform3D(Basis.IDENTITY, Vector3(EYE.x - center.x, 0, center.y - EYE.y))
		cast.arc(Smith.EDGE, 0.001, 0.44, top + 0.22, DEPTH, PI / 8, TAU, 8)
		cast.arc(Smith.LACQUER, 0.001, 0.36, top + 0.27, 0.1, PI / 8, TAU, 8)
		Smith.plate(cast, Smith.SEAM, Smith.SEAM, Vector3(0, top + 0.28, 0), Vector3(0.50, 0.06, 0.13), 0.06, 0.02)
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
	Smith.ribbon(cast, Smith.IRON, Smith.EDGE, [from, to], [width * 0.64, width * 0.64], 0.06, 0.2, 0.05, 0.5, 0.0, true)
	Smith.ribbon(cast, Smith.RED, Smith.GLINT, [from, to], [width * 0.46, width * 0.46], 0.12, 0.07, 0.05, 0.5, 0.10)
	return {"mesh": Smith.finish(cast), "at": Vector3(center.x, center.y, DEPTH * 0.5 + 0.2), "stage": data[4]}
