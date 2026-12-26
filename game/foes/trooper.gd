extends Node3D
## The mount of one machine of the army, in the place of Factory.Hover. It tells the shader what its unit
## is doing. The unit says so in `figure` (wound up, striking, hurt, broken) and `heading`; a model on show
## has no unit and just walks on the spot.

const TURN := 7.0  # Radians per second.

var altitude := 0.0
var phase := 0.0
var sway := 1.0
var body: MeshInstance3D
var act := Vector4.ZERO
var gait := Vector3(1.0, 0.0, 0.0)
var _unit: Node3D
var _last := Vector3.INF
var _seen_act := Vector4.INF
var _seen_gait := Vector3.INF


func _ready() -> void:
	body = get_node_or_null("Armor")
	gait.z = phase * 5.0
	var host := get_parent().get_parent() if get_parent() else null
	if host is Node3D and &"figure" in host:
		_unit = host
		gait.y = _unit.heading
	_tell()


func _process(delta: float) -> void:
	if _unit:
		act = _unit.figure
		gait.y = rotate_toward(gait.y, _unit.heading, TURN * delta)
		if delta > 0.0:
			var here := _unit.global_position
			var speed := here.distance_to(_last) / delta if _last.is_finite() else 0.0
			gait.x = move_toward(gait.x, clampf(speed, 0.0, 1.0), delta * 6.0)
			_last = here
	_tell()


## Only what changed: most of the crowd just walks.
func _tell() -> void:
	if not body:
		return
	if not act.is_equal_approx(_seen_act):
		_seen_act = act
		body.set_instance_shader_parameter(&"act", act)
	if absf(gait.y - _seen_gait.y) > 0.03 or absf(gait.x - _seen_gait.x) > 0.05 or gait.z != _seen_gait.z:
		_seen_gait = gait
		body.set_instance_shader_parameter(&"gait", gait)
