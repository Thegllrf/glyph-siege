extends "res://boss/blow.gd"
## An order of the general: a command tablet falls into the marked circle.

const Armour := preload("res://boss/armour.gd")
const RADIUS := 2.5
const FALLING := 0.24
const HEIGHT := 11.0
static var _cast: ArrayMesh
var _mark := _paint(preload("res://giant/mark.gdshader"))
var _skin := _paint(preload("res://boss/armour.gdshader"))
var _tablet: MeshInstance3D
var _script := Label3D.new()


func _init() -> void:
	super()
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * RADIUS * 2.0
	_layer(ground, _mark).position.y = 0.06
	_tablet = _layer(_shape(), _skin)
	_skin.set_shader_parameter("heat", 2.6)
	_skin.render_priority = 0
	_script.text = "令"
	_script.font_size = 160
	_script.pixel_size = 0.0065
	_script.outline_size = 0
	_script.modulate = Color(1.0, 0.72, 0.30)
	_script.position = Vector3(0, 0.24, 0)
	_script.rotation.x = -PI / 2
	_tablet.add_child(_script)


static func _shape() -> ArrayMesh:
	if not _cast:
		var cast := Armour.Cast.new()
		const Smith := Armour.Smith
		Smith.plate(cast, Smith.TRIM, Smith.GOLD, Vector3.ZERO, Vector3(1.36, 0.28, 2.5), 0.3, 0.05)
		Smith.plate(cast, Smith.LACQUER, Smith.EDGE, Vector3.ZERO, Vector3(1.18, 0.40, 2.3), 0.26, 0.05)
		cast.plate(Smith.SEAM, Vector3(0, 0.19, 0.92), Vector3(0.7, 0.06, 0.07))
		cast.plate(Smith.SEAM, Vector3(0, 0.19, -0.92), Vector3(0.7, 0.06, 0.07))
		Smith.plate(cast, Smith.TRIM, Smith.GOLD, Vector3(0, 0, 1.5), Vector3(0.5, 0.2, 0.7), 0.24, 0.03)
		_cast = Smith.finish(cast)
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
	_tablet.basis = Basis(Vector3.RIGHT, -0.22) * Basis(Vector3.BACK, 0.12) * Armour.UPRIGHT
	_tablet.position = Vector3(0, 1.15 + HEIGHT * (1.0 - t * t) - 3.4 * sink, 0)
	_skin.set_shader_parameter("flash", 0.35 * exp(-9.0 * maxf(0.0, since)))
