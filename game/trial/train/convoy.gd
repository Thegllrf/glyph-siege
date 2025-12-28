extends Node3D
## Draws everything of 一字长蛇 that stands on the board: letters, the marks under them and the arrows over them.
## Every step the rules say again what there is, from `clear` to `show_all`. One MultiMesh for each kind of thing, so the
## longest train costs as many draw calls as the shortest, and no node is made or freed in the fight.

const Letters := preload("res://trial/train/letters.gd")
const ROOM := 40 # Of one kind at once: the tail, what lies on the board and what the enemies carry.
const OVER := -1000.0 # As `roll`: in front of everything that stands on the board.
const HERE := AABB(Vector3(-40, -4, -40), Vector3(80, 20, 80))

var _layers := {} # Name -> MultiMesh.
var _count := {}


func _ready() -> void:
	top_level = true
	for kind: String in Letters.STROKES:
		_layer(kind, Letters.mesh(kind))
		if kind != Letters.WILD:
			_layer(kind + "!", Letters.mesh(kind, true))
	var plane := PlaneMesh.new()
	plane.size = Vector2(2, 2)
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://trial/train/mark.gdshader")
	skin.render_priority = -3 # Under the machines.
	plane.material = skin
	_layer("mark", plane, false)
	_layer("arrow", Letters.arrow())
	_layer("me", Letters.arrow(Color("1fe0a8"), false), false)
	_layer("rod", Letters.rod())
	clear()
	show_all()


func _layer(id: String, mesh: Mesh, shadow := true) -> void:
	var view := MultiMeshInstance3D.new()
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = true # Without them the browser's renderer multiplies the paint by nothing: all black.
	many.mesh = mesh
	many.instance_count = ROOM * (2 if id == "mark" else 1)
	many.custom_aabb = HERE
	for i in many.instance_count:
		many.set_instance_color(i, Color.WHITE)
	view.multimesh = many
	if not shadow:
		view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)
	_layers[id] = many


func clear() -> void:
	for id: String in _layers:
		_count[id] = 0


## kind: as in Letters, with "!" behind it for its great one. glow, flash: 0 to 1. left: of its colour.
func letter(kind: String, at: Transform3D, glow := 0.0, flash := 0.0, left := 1.0, roll := 0.0) -> void:
	_put(kind, at, Color(glow, flash, left, roll))


## A round mark on the ground. full: how much of its ring is still there. pulse: how strongly it calls.
func mark(at: Vector3, reach: float, color: Color, full := 1.0, pulse := 0.0, shade := 0.5, over := false) -> void:
	var n := _put("mark", Transform3D(Basis.from_scale(Vector3(reach, 1, reach)), Vector3(at.x, 0.05, at.z)), Color(full, pulse, shade, float(over)))
	if n >= 0:
		_layers.mark.set_instance_color(n, color)


func arrow(at: Vector3, size: float) -> void:
	_put("arrow", Transform3D(Basis.from_scale(Vector3.ONE * size), at), Color(0.6, 0, 1, OVER))


## Over the mech: here I am.
func me(at: Vector3) -> void:
	_put("me", Transform3D(Basis.from_scale(Vector3(1.35, 1.35, 1.35)), at), Color(0.12, 0, 1, OVER))


## What couples two of them, a hand above the ground.
func rod(from: Vector3, to: Vector3) -> void:
	var way := (to - from) * Vector3(1, 0, 1)
	if way.length() < 0.2:
		return
	var turned := Basis.looking_at(way)
	turned.z *= way.length()
	_put("rod", Transform3D(turned, (from + to) * 0.5 * Vector3(1, 0, 1) + Vector3(0, 0.3, 0)), Color(0.1, 0, 1, 0))


func _put(id: String, at: Transform3D, own: Color) -> int:
	var n: int = _count[id]
	var many: MultiMesh = _layers[id]
	if n >= many.instance_count:
		return -1
	many.set_instance_transform(n, at)
	many.set_instance_custom_data(n, own)
	_count[id] = n + 1
	return n


func show_all() -> void:
	for id: String in _layers:
		_layers[id].visible_instance_count = _count[id]
