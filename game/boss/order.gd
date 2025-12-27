extends "res://boss/blow.gd"
## An order of the general: a command tablet falls into the marked circle.

const Paint := preload("res://bone/paint.gd")
const RADIUS := 2.5
const FALLING := 0.24
const HEIGHT := 11.0
const GOLD := {"cut": Color("f0b03c"), "second": Color("8a1408"), "heat": 2.4, "reach": 1.0}
static var _cast: Mesh
var _mark := _paint(preload("res://giant/mark.gdshader"))
var _skin := Paint.skin("cinnabar")
var _tablet: MeshInstance3D


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * RADIUS * 2.0
	_layer(ground, _mark).position.y = 0.06
	_tablet = _layer(_shape(), _skin)
	for key: String in GOLD:
		_skin.set_shader_parameter(key, GOLD[key])


## The tablet with its word 令, see blender/bone/general.py.
static func _shape() -> Mesh:
	if not _cast:
		var model: Node = preload("res://bone/tablet.glb").instantiate()
		_cast = (model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		model.free()
	return _cast


func begin(at: Vector3, seconds: float) -> void:
	global_position = Vector3(at.x, 0, at.z)
	_start(seconds)


func covers(point: Vector3, margin := 0.0) -> bool:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length() <= RADIUS + margin


func _draw(since: float) -> void:
	_mark.set_shader_parameter("progress", 1.0 + since / warning if since < 0.0 else 1.0 + minf(1.0, since / 0.35))
	_tablet.visible = since > -FALLING
	var t := clampf(1.0 + since / FALLING, 0.0, 1.0)
	var sink := smoothstep(0.25, LIFE, since)
	_tablet.basis = Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.BACK, 0.12)
	_tablet.position = Vector3(0, 1.15 + HEIGHT * (1.0 - t * t) - 3.4 * sink, 0)
	_skin.set_shader_parameter("flash", 0.15 * exp(-9.0 * maxf(0.0, since)))
