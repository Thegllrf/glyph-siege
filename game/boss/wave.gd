extends "res://boss/blow.gd"
## A ring of fire that spreads from the general over the whole board, with one gap in it.
## It strikes when its front passes the pilot. After that it is harmless.

const SPEED := 6.5
const GAP := 0.42 # Half of its angle.
const BAND := 0.6
const Board := preload("res://wave/board.gd")
const RISE := 1.3
var gap := 0.0
var radius := 0.0
var _limit := 0.0
var _was := INF
var _mark := _paint(preload("res://boss/ring.gdshader"))
var _fire := _paint(preload("res://boss/flame.gdshader"))
var _wall: MeshInstance3D


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * Board.edge * 2.0
	var floor_view := _layer(ground, _mark)
	floor_view.top_level = true
	floor_view.position.y = 0.05
	var hoop := CylinderMesh.new()
	hoop.top_radius = 1.0
	hoop.bottom_radius = 1.0
	hoop.height = RISE
	hoop.radial_segments = 72
	hoop.rings = 0
	hoop.cap_top = false
	hoop.cap_bottom = false
	_wall = _layer(hoop, _fire)
	_wall.position.y = RISE * 0.5
	_fire.set_shader_parameter("rise", RISE)
	_fire.set_shader_parameter("board", Board.edge + 0.1)
	_fire.set_shader_parameter("front", 99.0)
	for skin: ShaderMaterial in [_mark, _fire]:
		skin.set_shader_parameter("half_gap", GAP)


func begin(at: Vector3, toward: float, seconds: float) -> void:
	global_position = Vector3(at.x, 0, at.z)
	gap = toward
	radius = 0.0
	_was = INF
	_limit = Vector2(absf(at.x) + Board.edge, absf(at.z) + Board.edge).length()
	for skin: ShaderMaterial in [_mark, _fire]:
		skin.set_shader_parameter("origin", Vector2(at.x, at.z))
		skin.set_shader_parameter("gap", gap)
	_start(seconds)


func advance(delta: float, target: Vector3) -> bool:
	age += delta
	radius = maxf(0.0, age - warning) * SPEED
	var away := _flat(target).length()
	var now := not struck and age >= warning and _was >= radius - SPEED * delta and away <= radius
	_was = away
	struck = struck or now or radius > _limit
	if radius > _limit:
		stop()
	_draw(age - warning)
	return now


func threatens(point: Vector3, margin := 0.0) -> bool:
	return live and not struck and _flat(point).length() > radius - margin and not _open(point, margin)


## The burning band itself.
func covers(point: Vector3, _margin := 0.0) -> bool:
	return absf(_flat(point).length() - radius) <= BAND and not _open(point, 0.0)


func _open(point: Vector3, margin: float) -> bool:
	var offset := _flat(point)
	var aside := absf(angle_difference(gap, offset.angle()))
	return aside < GAP and offset.length() * sin(minf(PI / 2, GAP - aside)) >= margin


func _flat(point: Vector3) -> Vector2:
	return Vector2(point.x - global_position.x, point.z - global_position.z)


func _draw(since: float) -> void:
	_mark.set_shader_parameter("progress", 1.0 + minf(0.0, since) / warning)
	_mark.set_shader_parameter("radius", radius)
	_mark.set_shader_parameter("clock", age)
	_wall.visible = radius > 0.05
	_wall.scale = Vector3(maxf(0.05, radius), 1, maxf(0.05, radius))
	_fire.set_shader_parameter("clock", age)
	_fire.set_shader_parameter("strength", 1.0 - 0.45 * radius / maxf(1.0, _limit))
