extends "res://boss/blow.gd"
## A strip of the board along which the dragon is going to fly. It strikes where the dragon is, not all at once.

const HALF := 1.5
const SPEED := 27.0
const LONGEST := 30.0
const RISE := 1.5
## The strike reaches this far before the middle of the front and behind it.
const AHEAD := 2.2
const BEHIND := 0.8
var from := Vector3.ZERO
var way := Vector3.RIGHT
var length := 10.0
var passed := 0.0
var _before := 0.0
var _mark := _paint(preload("res://dragon/dive.gdshader"))
var _over := _paint(preload("res://dragon/over.gdshader"))
var _fire := _paint(preload("res://boss/flame.gdshader"))
var _wall: MeshInstance3D


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2(LONGEST, HALF * 2.0)
	ground.center_offset.x = LONGEST * 0.5
	_layer(ground, _mark).position.y = 0.055
	_layer(ground, _over).position.y = 0.055
	var block := BoxMesh.new()
	block.size = Vector3(LONGEST, RISE, HALF * 1.3)
	_wall = _layer(block, _fire)
	_wall.position = Vector3(LONGEST * 0.5, RISE * 0.5, 0)
	_fire.set_shader_parameter("rise", RISE)


func begin(start: Vector3, end: Vector3, seconds: float) -> void:
	from = start
	way = (end - start).normalized()
	length = minf(LONGEST, start.distance_to(end))
	passed = 0.0
	_before = 0.0
	global_transform = Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)), start)
	_mark.set_shader_parameter("length", length + AHEAD - 1.1) # The arrow adds 1.1.
	_over.set_shader_parameter("size", Vector2(length + AHEAD, HALF))
	_start(seconds)


func flying() -> bool:
	return live and age >= warning and not struck


func spot() -> Vector3:
	return from + way * passed


## True in every tick in which the dragon flies along it.
func advance(delta: float, _target: Vector3) -> bool:
	age += delta
	var was := struck
	_before = passed
	passed = clampf((age - warning) * SPEED, 0.0, length)
	struck = passed >= length
	if age >= warning + length / SPEED + LIFE:
		stop()
	_draw(age - warning)
	return age >= warning and not was


func covers(point: Vector3, margin := 0.0) -> bool:
	return _within(point, _before - BEHIND, passed + AHEAD, margin)


func threatens(point: Vector3, margin := 0.0) -> bool:
	return live and not struck and _within(point, passed - BEHIND, length + AHEAD, margin)


func _within(point: Vector3, near: float, far: float, margin: float) -> bool:
	var offset := (point - from) * Vector3(1, 0, 1)
	var along := offset.dot(way)
	return along >= near - margin and along <= far + margin and absf(offset.cross(way).y) <= HALF + margin


func _draw(since: float) -> void:
	var gone := maxf(0.0, since - length / SPEED) / LIFE
	_mark.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + minf(1.0, gone))
	_mark.set_shader_parameter("passed", passed if since >= 0.0 else -1.0)
	_mark.set_shader_parameter("clock", age)
	_over.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + minf(1.0, since * 8.0)) # In flight it would lie over the dragon.
	_wall.visible = since >= 0.0
	_fire.set_shader_parameter("front", passed - LONGEST * 0.5)
	_fire.set_shader_parameter("clock", age)
	_fire.set_shader_parameter("strength", 0.42 * (1.0 - smoothstep(0.0, 1.0, gone)))
