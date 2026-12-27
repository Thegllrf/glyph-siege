extends Node3D
## One second weapon: its module over the shoulder of the mech and its rhythm. bolt.gd, moon.gd and arrow.gd
## say what it does.

const Roster := preload("res://arms/roster.gd")
const Stage := preload("res://fx/stage.gd")
## Where the module stands, in metres beside the machine, and how high the shoulder below it is: for the left and the
## right side. Outside of the character, and under the barrel of 炮.
const SPOTS := {
	"車": [Vector3(-1.75, 2.95, -0.60), 1.95, Vector3(1.75, 2.95, -0.60), 1.95],
	"馬": [Vector3(-1.55, 2.40, -0.45), 1.10, Vector3(1.75, 2.30, -0.90), 1.10],
	"炮": [Vector3(-2.15, 1.85, 0.10), 0.80, Vector3(2.15, 2.20, -0.30), 1.00],
	"象": [Vector3(-1.80, 2.75, -0.60), 1.70, Vector3(1.80, 2.75, -0.60), 1.70],
}
const FOOT := 0.52 # From the middle of the module down to its dish.

var id := ""
var level := 0
var arms: Node3D
var stats := {} # Those of the level.
var kick := 0.0 # 1 when it has just fired.
var _module: MeshInstance3D
var _bracket: MeshInstance3D
var _side := 1.0
var _grown := 1.0 # Seconds since the last level.
var _age := 0.0


func setup(owner_node: Node3D, name_: String, side: float) -> void:
	arms = owner_node
	id = name_
	_side = side
	_age = side
	_module = arms.piece(_label(1))
	_module.material_override = _module.material_override.duplicate() # Its light is its own.
	arms.pilot.add_child(_module)
	_bracket = arms.piece("bracket")
	arms.pilot.add_child(_bracket)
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
	for part in [_module, _bracket]:
		if is_instance_valid(part):
			part.queue_free()


func _process(delta: float) -> void:
	_age += delta
	_grown += delta
	kick = move_toward(kick, 0.0, delta * 3.0)
	_module.visible = not arms.hidden()
	_bracket.visible = _module.visible
	# Comes out with a jump, sways a little, sinks when it fires.
	var size := 1.0 if _grown > 0.5 else maxf(0.05, 1.0 - pow(1.0 - _grown * 2.0, 2.0) * cos(_grown * 11.0))
	var spots: Array = SPOTS[arms.glyph()]
	var first := 0 if _side < 0.0 else 2
	var spot: Vector3 = spots[first] + Vector3.UP * (0.02 * sin(_age * 2.3) - 0.16 * kick * kick)
	var body: Transform3D = arms.body()
	_module.transform = body * Transform3D(Basis.from_scale(Vector3.ONE * size), spot)
	var high: float = spot.y - FOOT - spots[first + 1]
	_bracket.transform = body * Transform3D(Basis(Vector3.UP, PI if _side < 0.0 else 0.0) * Basis.from_scale(Vector3(1, high, 1)), spot - Vector3.UP * FOOT)
	_module.material_override.set_shader_parameter(&"strike", clampf(maxf(kick, 1.0 - _grown * 2.0), 0.0, 1.0))
	_pose(delta)


## Movement of its own.
func _pose(_delta: float) -> void:
	pass
