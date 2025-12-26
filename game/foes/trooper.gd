extends Node3D
## The mount of one machine of the army, in the place of Factory.Hover. It tells the shader what its unit
## is doing. The unit says so in `figure` (wound up, striking, hurt, broken) and `heading`; a model on show
## has no unit and just walks on the spot.

const BIRTH_TIME := 0.4
const FALL_TIME := 0.5

var altitude := 0.0
var phase := 0.0
var sway := 1.0
var turn := 7.0  # Radians per second.
var body: MeshInstance3D
var act := Vector4.ZERO
var gait := Vector3(1.0, 0.0, 0.0)
var _unit: Node3D
var _born := 1.0
var _shadow: Node3D
var _spread: Vector3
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
		_born = 0.0
		act.w = -1.0
	_shadow = get_node_or_null("../Skirt")
	if _shadow:
		_spread = _shadow.scale
	_tell()


## The last thing a unit does: it folds up, sinks into the board and is gone. A large one lies there for a while.
static func fell(unit: Node3D, rest := 0.0) -> void:
	var fall := unit.create_tween()
	fall.tween_property(unit, "figure:w", 0.55, FALL_TIME * 0.55)
	fall.tween_property(unit, "figure:w", 1.0, FALL_TIME * 0.45).set_delay(rest)
	fall.tween_callback(unit.queue_free)


func _process(delta: float) -> void:
	if _unit:
		act = _unit.figure
		_born = minf(1.0, _born + delta / BIRTH_TIME)
		if act.w <= 0.0:
			act.w = _born - 1.0
		gait.y = rotate_toward(gait.y, _unit.heading, turn * delta)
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
		if _shadow and act.w > 0.0:
			_shadow.scale = _spread * maxf(0.01, 1.0 - act.w)
	if absf(gait.y - _seen_gait.y) > 0.03 or absf(gait.x - _seen_gait.x) > 0.05 or gait.z != _seen_gait.z:
		_seen_gait = gait
		body.set_instance_shader_parameter(&"gait", gait)
