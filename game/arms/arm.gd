extends Node3D
## One second weapon: its module over the shoulder of the mech and its rhythm. bolt.gd, moon.gd and arrow.gd
## say what it does.

const Roster := preload("res://arms/roster.gd")
const Stage := preload("res://fx/stage.gd")
const SPOT := Vector3(1.2, 4.15, 0.0) # Free on all four mechs, see growth/spots.gd.
const HEAD := 0.8 # Farther out on the side of the head of 馬.

var id := ""
var level := 0
var arms: Node3D
var stats := {} # Those of the level.
var kick := 0.0 # 1 when it has just fired.
var _module: MeshInstance3D
var _side := 1.0
var _grown := 1.0 # Seconds since the last level.
var _age := 0.0


func setup(owner_node: Node3D, name_: String, side: float) -> void:
	arms = owner_node
	id = name_
	_side = side
	_age = side
	_module = arms.piece(_label(1))
	arms.pilot.add_child(_module)
	_prepare()


func grow(to: int) -> void:
	level = to
	for key: String in Roster.ARMS[id]:
		stats[key] = Roster.ARMS[id][key][level - 1]
	_module.mesh = arms.shape(_label(level))
	_grown = 0.0
	_refit()


## Draws everything once where nobody sees it.
func rehearse(owner_node: Node3D) -> void:
	arms = owner_node
	arms.add_child(self)
	set_physics_process(false)
	set_process(false)
	position.y = -3.0
	add_child(arms.piece(_label(1)))
	_prepare()


## Where shots leave the module.
func mouth() -> Vector3:
	return _module.global_position


func _label(_level: int) -> String:
	return ""


## Once, for nodes of its own.
func _prepare() -> void:
	pass


## After a new level.
func _refit() -> void:
	pass


func _exit_tree() -> void:
	if is_instance_valid(_module):
		_module.queue_free()


func _process(delta: float) -> void:
	_age += delta
	_grown += delta
	kick = move_toward(kick, 0.0, delta * 3.0)
	_module.visible = not arms.hidden()
	# Comes out with a jump, hangs in the air, sinks when it fires.
	var size := 1.0 if _grown > 0.5 else 1.0 - pow(1.0 - _grown * 2.0, 2.0) * cos(_grown * 11.0)
	_module.scale = Vector3.ONE * maxf(0.05, size)
	var out := HEAD if _side > 0.0 and arms.glyph() == "馬" else 0.0
	_module.position = (SPOT + Vector3(out, 0, 0)) * Vector3(_side, 1, 1) + Vector3.UP * (0.07 * sin(_age * 2.3) - 0.22 * kick * kick)
	_module.set_instance_shader_parameter(&"heat", maxf(kick, 1.0 - _grown * 2.0))
	_pose(delta)


## Movement of its own.
func _pose(_delta: float) -> void:
	pass
