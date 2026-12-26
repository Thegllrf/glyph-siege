extends "res://boss/blow.gd"
## The coil tightens: everything within the ring of the body, the core first of all, is squeezed.

const RADIUS := 3.2
var _mark := _paint(preload("res://giant/mark.gdshader"))


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * RADIUS * 2.0
	_layer(ground, _mark).position.y = 0.06


func begin(at: Vector3, seconds: float) -> void:
	global_position = Vector3(at.x, 0, at.z)
	_start(seconds)


func covers(point: Vector3, margin := 0.0) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= RADIUS + margin


func _draw(since: float) -> void:
	_mark.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + minf(1.0, since / LIFE))
