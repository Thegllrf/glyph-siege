extends RefCounted
## Huge characters of stone that older battles left behind, half sunk and broken.
## Strokes are drawn in a box of 10 by 10 and cut into blocks.

const ROCK := Color("3a4a49")
const MOSS := Color("2d4642")
const BING := [[Vector2(7.0, 9.8), Vector2(3.0, 8.9)], [Vector2(3.0, 9.2), Vector2(3.0, 3.8)], [Vector2(3.2, 6.7), Vector2(8.3, 6.7)],
	[Vector2(6.5, 6.7), Vector2(6.5, 3.8)], [Vector2(.3, 3.6), Vector2(9.7, 3.6)], [Vector2(3.8, 2.7), Vector2(1.2, -.2)], [Vector2(6.2, 2.7), Vector2(8.9, -.2)]]
const SHI := [[Vector2(.5, 6.2), Vector2(9.5, 6.2)], [Vector2(5, 10.2), Vector2(5, .6)], [Vector2(1.9, .8), Vector2(8.1, .8)]]
const ZU := [[Vector2(4.5, 10.2), Vector2(5.4, 9.0)], [Vector2(1.0, 8.5), Vector2(9.0, 8.5)], [Vector2(3.5, 8.1), Vector2(1.4, 5.3)], [Vector2(3.1, 7.0), Vector2(4.6, 5.5)],
	[Vector2(7.1, 8.1), Vector2(5.4, 5.3)], [Vector2(6.8, 7.0), Vector2(8.9, 5.3)], [Vector2(.4, 3.8), Vector2(9.6, 3.8)], [Vector2(5, 5.0), Vector2(5, -.6)]]

var _tool: SurfaceTool
var _dice := RandomNumberGenerator.new()
var _place := Transform3D.IDENTITY


func carve(tool: SurfaceTool) -> void:
	_tool = tool
	_dice.seed = 77
	_glyph(BING, Vector3(19, -8.0, -63), 2.1, Vector3(-.05, -.22, -.12), 4)
	_glyph(SHI, Vector3(-31, -8.5, -67), 2.1, Vector3(.05, .30, .15), 1)
	_glyph(ZU, Vector3(-3, -10.0, -88), 1.9, Vector3(0, .25, -.42), 6)


## The stroke with the number `broken` has lost its middle.
func _glyph(strokes: Array, at: Vector3, size: float, turn: Vector3, broken: int) -> void:
	_place = Transform3D(Basis.from_euler(turn).scaled(Vector3.ONE * size), at)
	for i in strokes.size():
		var a: Vector2 = strokes[i][0] - Vector2(5, 0)
		var b: Vector2 = strokes[i][1] - Vector2(5, 0)
		if i == broken:
			_stroke(a, a.lerp(b, .38))
			var fall := Vector2(.35, -.75)
			_stroke(a.lerp(b, .56) + fall, b + fall * 1.5)
		else:
			_stroke(a, b)


func _stroke(a: Vector2, b: Vector2) -> void:
	var along := (b - a).normalized()
	var side := along.orthogonal()
	var count := maxi(2, int(a.distance_to(b) / 1.5))
	var last := _section(a, side, .8)
	_cap(last, true)
	for i in range(1, count + 1):
		var next := _section(a.lerp(b, float(i) / count) + side * _dice.randf_range(-.07, .07), side, .8 if i == count else 1.0)
		for k in 8:
			_face(last[k], last[(k + 1) % 8], next[(k + 1) % 8], next[k])
		last = next
	_cap(last, false)


## Eight corners around the stroke, chamfered and uneven.
func _section(at: Vector2, side: Vector2, share: float) -> PackedVector3Array:
	var ring := PackedVector3Array()
	var wide := .62 * share * _dice.randf_range(.88, 1.12)
	for corner: Vector2 in [Vector2(-1, .5), Vector2(-.62, 1), Vector2(.62, 1), Vector2(1, .5), Vector2(1, -.5), Vector2(.62, -1), Vector2(-.62, -1), Vector2(-1, -.5)]:
		var flat := at + side * corner.x * wide * _dice.randf_range(.92, 1.05)
		ring.append(_place * Vector3(flat.x, flat.y, corner.y * .72))
	return ring


func _cap(ring: PackedVector3Array, first: bool) -> void:
	for k in range(1, 7):
		if first:
			_face(ring[0], ring[k + 1], ring[k], ring[0])
		else:
			_face(ring[0], ring[k], ring[k + 1], ring[0])


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tool.set_color(Color(ROCK.lerp(MOSS, _dice.randf()), 0))
	for corner: Vector3 in ([a, b, c, a, c, d] if a != d else [a, b, c]):
		_tool.add_vertex(corner)
