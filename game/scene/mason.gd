extends "res://core/forge/casting.gd"
## Casts like the forge, but everything ends up in one surface, so a whole rim is one draw call.
## The colour and its nature (metal, lamp) travel with the vertices.

const COAT := [
	[Color("0e1316"), .1, 0.0], [Color("192023"), .1, 0.0], [Color("283234"), .1, 0.0],
	[Color("6f7f80"), .6, 0.0], [Color("7a5526"), .7, 0.0], [Color("d0a548"), .75, 0.0],
	[Color("3df5d8"), 0.0, 1.0], [Color("ffb055"), 0.0, .9], [Color("0b4a42"), .1, 0.0],
	[Color("dfe9dd"), .05, 0.0]]
const DEEP_JADE := 8
const PALE_JADE := 9
var pivot := Vector2.ZERO # Written to UV2: phase and height for the pieces that move.
# Plain lists instead of a SurfaceTool, which takes 80 MB for the rim while it works. A browser never gives that back.
var _points := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()
var _uv := PackedVector2Array()
var _uv2 := PackedVector2Array()
var _index := PackedInt32Array()
var _fans: Array[Vector3i] = [Vector3i.ZERO, Vector3i.ZERO] # The corners of the last two triangles.


func _quad(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var coat: Array = COAT[key]
	var normal := frame.basis * (c - a).cross(b - a).normalized()
	var at := [frame * a, frame * b, frame * c]
	var own := [-1, -1, -1]
	if a != d:
		at.append(frame * d)
		own.append(-1)
	else: # The faces of a plate are fans, above and below in turn: each triangle shares two corners with the last but one.
		for fan in _fans:
			if _points and _points[fan.x] == at[0] and _normals[fan.x] == normal and _colors[fan.x] == coat[0]:
				if _points[fan.z] == at[1]:
					own = [fan.x, fan.z, -1]
				elif _points[fan.y] == at[2]:
					own = [fan.x, -1, fan.y]
	for i in at.size():
		if own[i] < 0:
			own[i] = _points.size()
			_points.append(at[i])
			_normals.append(normal)
			_colors.append(coat[0])
			_uv.append(Vector2(coat[1], coat[2]))
			_uv2.append(pivot)
	for i: int in ([0, 1, 2, 0, 2, 3] if a != d else [0, 1, 2]):
		_index.append(own[i])
	if a == d:
		_fans = [_fans[1], Vector3i(own[0], own[1], own[2])]


## A piece from any four corners, given clockwise from outside.
func facet(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_quad(key, a, b, c, d)


## Everything so far in one surface.
func cast() -> ArrayMesh:
	var lists := []
	lists.resize(Mesh.ARRAY_MAX)
	lists[Mesh.ARRAY_VERTEX] = _points
	lists[Mesh.ARRAY_NORMAL] = _normals
	if _colors:
		lists[Mesh.ARRAY_COLOR] = _colors
	lists[Mesh.ARRAY_TEX_UV] = _uv
	lists[Mesh.ARRAY_TEX_UV2] = _uv2
	lists[Mesh.ARRAY_INDEX] = _index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, lists)
	return mesh


## Cloth that hangs from its upper edge. UV runs across and down.
func strip(corner: Vector3, wide: float, tall: float, phase: float) -> void:
	var first := _points.size()
	for row in 13:
		for x in 2:
			var uv := Vector2(x, row / 12.0)
			_points.append(corner + Vector3(wide * uv.x, -tall * uv.y, 0))
			_normals.append(Vector3.BACK)
			_uv.append(uv)
			_uv2.append(Vector2(phase, 0))
	for row in 12:
		for i: int in [0, 1, 3, 0, 3, 2]:
			_index.append(first + row * 2 + i)
