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
var _whole := SurfaceTool.new()


func _init() -> void:
	_whole.begin(Mesh.PRIMITIVE_TRIANGLES)


func _quad(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var coat: Array = COAT[key]
	_whole.set_normal(frame.basis * (c - a).cross(b - a).normalized())
	_whole.set_color(coat[0])
	_whole.set_uv(Vector2(coat[1], coat[2]))
	_whole.set_uv2(pivot)
	for corner: Vector3 in ([a, b, c, a, c, d] if a != d else [a, b, c]):
		_whole.add_vertex(frame * corner)


## A piece from any four corners, given clockwise from outside.
func facet(key: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	_quad(key, a, b, c, d)


func finish(parent: Node3D, skin: Material) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	_whole.index() # Shared corners are worked out once: a third fewer.
	piece.mesh = _whole.commit()
	piece.material_override = skin
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(piece)
	return piece


## Cloth that hangs from its upper edge. UV runs across and down.
func strip(corner: Vector3, wide: float, tall: float, phase: float) -> void:
	_whole.set_normal(Vector3.BACK)
	_whole.set_uv2(Vector2(phase, 0))
	for row in 12:
		for near: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			var uv := Vector2(near.x, (row + near.y) / 12.0)
			_whole.set_uv(uv)
			_whole.add_vertex(corner + Vector3(wide * uv.x, -tall * uv.y, 0))
