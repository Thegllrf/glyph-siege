extends Node3D
## The mount of one machine of the army, in the place of Factory.Hover. It tells the shader what its unit
## is doing. The unit says so in `figure` (wound up, striking, hurt, broken) and `heading`; a model on show
## has no unit and just walks on the spot.

const Crowd := preload("res://foes/crowd.gd")
const BIRTH_TIME := 0.4
const FALL_TIME := 0.5

var altitude := 0.0
var phase := 0.0
var sway := 1.0
var turn := 7.0  # Radians per second.
var body: MeshInstance3D
var act := Vector4.ZERO
var gait := Vector3(1.0, 0.0, 0.0)
var path := 0.0 # How far it went, in metres, backwards below zero. Only for machines with wheels.
var _unit: Node3D
var _born := 1.0
var _shadow: Node3D
var _spread: Vector3
var _last := Vector3.INF
var _seen_act := Vector4.INF
var _seen_gait := Vector3.INF
var _seen_path := 0.0
var _wheels := false
var _slot := 0 # Its row in the table of the army, in the compatibility renderer only.


func _ready() -> void:
	body = get_node_or_null("Armor")
	if body:
		_slot = Crowd.enlist(body)
		_wheels = body.mesh.has_meta(&"wheels")
	gait.z = phase * 5.0
	var host := get_parent() # The unit itself, or the figure in it.
	if host and not &"figure" in host:
		host = host.get_parent()
	if host is Node3D and &"figure" in host:
		_unit = host
		gait.y = _unit.heading
		_born = 0.0
		act.w = -1.0
	_shadow = get_node_or_null("../Skirt")
	if _shadow:
		_spread = _shadow.scale
	_tell()


func _exit_tree() -> void:
	if _slot:
		Crowd.dismiss(body)
		_slot = 0


## The last thing a unit does: it folds up, sinks into the board and is gone. A large one lies there for a while.
static func fell(unit: Node3D, rest := 0.0) -> void:
	var fall := unit.create_tween()
	fall.tween_property(unit, "figure:w", 0.55, FALL_TIME * 0.55)
	fall.tween_property(unit, "figure:w", 1.0, FALL_TIME * 0.45).set_delay(rest)
	fall.tween_callback(unit.queue_free)


func _process(delta: float) -> void:
	if altitude == 0.0:
		rotation.x = 0.0 # It leans by itself and stands on the board.
	if _unit:
		act = _unit.figure
		if _born < 1.0:
			_born = minf(1.0, _born + delta / BIRTH_TIME)
		if act.w <= 0.0:
			act.w = _born - 1.0
		gait.y = rotate_toward(gait.y, _unit.heading, turn * delta)
		if delta > 0.0:
			var here := _unit.global_position
			var speed := here.distance_to(_last) / delta if _last.is_finite() else 0.0
			gait.x = move_toward(gait.x, clampf(speed, 0.0, 1.0), delta * 6.0)
			if _wheels and _last.is_finite():
				path += (here - _last).dot(Vector3(sin(gait.y), 0.0, cos(gait.y)))
			_last = here
	elif _wheels:
		path += gait.x * delta
	_tell()


## Only what changed: most of the crowd just walks.
func _tell() -> void:
	if not body:
		return
	if not act.is_equal_approx(_seen_act):
		_seen_act = act
		if _slot:
			Crowd.note(_slot, 0, Color(act.x, act.y, act.z, act.w))
		else:
			body.set_instance_shader_parameter(&"own_act", act)
		if _shadow and act.w > 0.0:
			_shadow.scale = _spread * maxf(0.01, 1.0 - act.w)
	if absf(gait.y - _seen_gait.y) > 0.03 or absf(gait.x - _seen_gait.x) > 0.05 or gait.z != _seen_gait.z or absf(path - _seen_path) > 0.005:
		_seen_gait = gait
		_seen_path = path
		if _slot:
			Crowd.note(_slot, 1, Color(gait.x, gait.y, gait.z, path))
		else:
			body.set_instance_shader_parameter(&"own_gait", Vector4(gait.x, gait.y, gait.z, path))
