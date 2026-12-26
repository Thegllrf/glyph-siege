extends RefCounted
## Huge characters of stone that older battles left behind, half sunk and broken.
## Strokes are drawn in a box of 10 by 10 and cut into blocks.

const ROCK := Color("3a4a49")
const MOSS := Color("2d4642")
const BING := [[Vector2(7.0, 9.8), Vector2(3.0, 8.9)], [Vector2(3.0, 9.2), Vector2(3.0, 3.8)], [Vector2(3.2, 6.7), Vector2(8.3, 6.7)],
	[Vector2(6.5, 6.7), Vector2(6.5, 3.8)], [Vector2(.3, 3.6), Vector2(9.7, 3.6)], [Vector2(3.8, 2.7), Vector2(1.2, -.2)], [Vector2(6.2, 2.7), Vector2(8.9, -.2)]]
const JU := [[Vector2(1.6, 9.3), Vector2(8.4, 9.3)], [Vector2(2.3, 7.7), Vector2(2.3, 3.3)], [Vector2(7.7, 7.7), Vector2(7.7, 3.3)],
	[Vector2(2.3, 7.5), Vector2(7.7, 7.5)], [Vector2(2.5, 5.5), Vector2(7.5, 5.5)], [Vector2(2.3, 3.5), Vector2(7.7, 3.5)],
	[Vector2(.3, 1.8), Vector2(9.7, 1.8)], [Vector2(5, 10.6), Vector2(5, -.8)]]

var _tool: SurfaceTool
var _dice := RandomNumberGenerator.new()
var _place := Transform3D.IDENTITY


func carve(tool: SurfaceTool) -> void:
	_tool = tool
	_dice.seed = 77
	_glyph(BING, Vector3(19, -8.0, -63), 2.1, Vector3(-.05, -.22, -.12), 4)
	_glyph(JU, Vector3(-31, -7.0, -69), 2.0, Vector3(.05, .24, .16), 2)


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
	var count := maxi(3, int(a.distance_to(b) / 1.1))
	var last := _section(a, side, 1.12)
	_cap(last, true)
	for i in range(1, count + 1):
		var next := _section(a.lerp(b, float(i) / count) + side * _dice.randf_range(-.07, .07), side, 1.08 if i == count else .86)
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
		ring.append(_place * Vector3(flat.x, flat.y, corner.y * .80))
	return ring


func _cap(ring: PackedVector3Array, first: bool) -> void:
	for k in range(1, 7):
		if first:
			_face(ring[0], ring[k + 1], ring[k], ring[0])
		else:
			_face(ring[0], ring[k], ring[k + 1], ring[0])


func _face(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_tool.set_color(Color(ROCK.lerp(MOSS, _dice.randf()), 0) if a != d else Color(ROCK.lightened(.1), 0))
	for corner: Vector3 in ([a, b, c, a, c, d] if a != d else [a, b, c]):
		_tool.add_vertex(corner)
