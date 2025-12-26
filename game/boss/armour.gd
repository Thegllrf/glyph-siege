extends RefCounted
## The flags on the back of the general 將. All its other parts are modelled in blender/xuan/lords.py, see giant/plating.gd.
## A part lies on its back (Y is its front) and is stood up by UPRIGHT.

const Cast := preload("res://core/forge/casting.gd")
const Smith := preload("res://foes/smith.gd")
const UPRIGHT := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
## The first strokes of the character are its left half.
const LEFT := 4
const RING := 3.05
const POLE := 4.3
static var _flags: Array[ArrayMesh] = []


## A pennant on a spear, planted at the origin. Side is where the cloth flies to.
static func flag(side: int) -> ArrayMesh:
	if _flags.is_empty():
		for way in [-1, 1]:
			_flags.append(_pennant(way))
	return _flags[0 if side < 0 else 1]


static func _pennant(side: int) -> ArrayMesh:
	var cast := Cast.new()
	cast.plate(Smith.LACQUER, Vector3(0, 0, -POLE * 0.5), Vector3(0.09, 0.09, POLE), 0.02, 0.02)
	cast.plate(Smith.IRON, Vector3(0, 0, -POLE), Vector3(0.24, 0.12, 0.16), 0.05, 0.03)
	cast.plate(Smith.EDGE, Vector3(0, 0, -POLE - 0.27), Vector3(0.15, 0.09, 0.42), 0.074, 0.02)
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
