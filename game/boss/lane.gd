extends "res://boss/blow.gd"
## 將軍: a file or a rank of the chess board is marked from edge to edge, then a ghostly 車 runs along it.

const HALF := 1.1
const Board := preload("res://wave/board.gd")
const RUN := 0.26
const RISE := 2.0
var file := true
var place := 0.0
var _length := Board.edge * 2.0 + 0.4
var _way := 1.0
var _mark := _paint(preload("res://boss/lane.gdshader"))
var _fire := _paint(preload("res://boss/flame.gdshader"))
var _wall: MeshInstance3D
var _ghost := Label3D.new()
var _script := Label3D.new()


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2(_length, HALF * 2.0)
	_layer(ground, _mark).position.y = 0.055
	var block := BoxMesh.new()
	block.size = Vector3(_length, RISE, HALF * 1.5)
	_wall = _layer(block, _fire)
	_wall.position.y = RISE * 0.5
	_fire.set_shader_parameter("rise", RISE)
	_fire.set_shader_parameter("board", Board.edge + 0.1)
	_mark.set_shader_parameter("board", Board.edge + 0.15)
	_text(_ghost, "車", 340, Color(1.0, 0.86, 0.55))
	_ghost.outline_size = 60
	_ghost.outline_modulate = Color(1.0, 0.16, 0.02, 0.8)
	_text(_script, "將軍", 170, Color(1.0, 0.80, 0.42))


func _text(label: Label3D, text: String, size: int, color: Color) -> void:
	label.text = text
	label.font_size = size
	label.pixel_size = 0.009
	label.outline_size = 0
	label.modulate = color
	label.no_depth_test = false
	add_child(label)


## `near` is where the pilot is: the name of the blow is written beside it.
func begin(along_file: bool, at: float, near: Vector3, seconds: float, way: float) -> void:
	file = along_file
	place = at
	_way = way
	global_transform = Transform3D(Basis(Vector3.UP, PI / 2) if file else Basis.IDENTITY,
		Vector3(at, 0, 0) if file else Vector3(0, 0, at))
	var beside := near.z if file else near.x
	beside -= signf(beside + 0.01) * 4.6
	_script.text = "將\n軍" if file else "將軍"
	_script.global_transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2),
		Vector3(at, 0.075, beside) if file else Vector3(beside, 0.075, at))
	_mark.set_shader_parameter("way", _way)
	_start(seconds)


func covers(point: Vector3, margin := 0.0) -> bool:
	return absf((point.x if file else point.z) - place) <= HALF + margin


func _draw(since: float) -> void:
	_mark.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + since / LIFE)
	_mark.set_shader_parameter("clock", age)
	_script.visible = since < 0.0
	_wall.visible = since >= 0.0
	_ghost.visible = since >= 0.0 and since < RUN
	if since < 0.0:
		return
	var front := (since / RUN - 0.5) * _length * _way
	# Local X is the world's -Z for a file.
	_ghost.position = Vector3(front, 1.9, 0)
	_ghost.global_basis = Basis(Vector3.RIGHT, -0.35)
	_fire.set_shader_parameter("front", front)
	_fire.set_shader_parameter("way", _way)
	_fire.set_shader_parameter("clock", age)
	_fire.set_shader_parameter("strength", 1.0 - smoothstep(RUN * 0.6, LIFE, since))
