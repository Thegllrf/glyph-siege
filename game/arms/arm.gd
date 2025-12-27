extends Node3D
## One second weapon: its module over the shoulder of the mech and its rhythm. bolt.gd, moon.gd and arrow.gd
## say what it does.

const Roster := preload("res://arms/roster.gd")
const Stage := preload("res://fx/stage.gd")
## For the left and the right side. Where the module stands and the elbow of its arm, in metres beside the machine:
## outside of the character, under the barrel of 炮, beside the resting swords of 車. Then the stroke out of which the arm
## grows, the place of the joint in the axes of that stroke, and where it looks.
const SPOTS := {
	"車": [[Vector3(-2.50, 2.35, -0.35), Vector3(-1.50, 1.86, -0.52), "Stroke_2", Vector3(-0.31, 0.68, -0.46), Vector3(-0.9, 0.2, -0.45)],
		[Vector3(2.50, 2.35, -0.35), Vector3(1.50, 1.86, -0.52), "Stroke_3", Vector3(0.31, 0.68, -0.46), Vector3(0.9, 0.2, -0.45)]],
	"馬": [[Vector3(-1.55, 2.40, -0.45), Vector3(-1.25, 1.48, -0.35), "Stroke_1", Vector3(-0.37, 0.24, -0.25), Vector3(-0.8, -0.2, -0.5)],
		[Vector3(1.75, 2.30, -0.90), Vector3(1.38, 1.40, -0.70), "Stroke_6", Vector3(2.17, 0.11, -0.54), Vector3(0.45, 0.75, -0.5)]],
	"炮": [[Vector3(-2.45, 1.85, 0.10), Vector3(-2.05, 1.12, -0.15), "Stroke_1", Vector3(-0.60, 0.01, -0.40), Vector3(-1.0, 0.0, 0.1)],
		[Vector3(2.35, 2.20, -0.30), Vector3(1.95, 1.45, -0.40), "Stroke_6", Vector3(0.68, 0.77, -0.77), Vector3(1.0, 0.0, 0.0)]],
	"象": [[Vector3(-1.95, 2.60, -0.60), Vector3(-1.55, 1.65, -0.45), "Stroke_3", Vector3(-0.40, -0.04, -0.51), Vector3(-1.0, 0.0, -0.2)],
		[Vector3(1.95, 2.60, -0.60), Vector3(1.55, 1.65, -0.45), "Stroke_4", Vector3(2.04, -0.71, -0.18), Vector3(1.0, 0.0, -0.2)]],
}
const FOOT := 0.52 # From the middle of the module down to its dish.

var id := ""
var level := 0
var arms: Node3D
var stats := {} # Those of the level.
var kick := 0.0 # 1 when it has just fired.
var _module: MeshInstance3D
var _joints: MultiMeshInstance3D # On the stroke, and the elbow.
var _bones: MultiMeshInstance3D
var _stroke: Node3D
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
	_joints = arms.flock("knuckle", 2)
	_bones = arms.flock("bone", 2)
	for part: MultiMeshInstance3D in [_joints, _bones]:
		part.multimesh.visible_instance_count = 2
		arms.pilot.add_child(part)
	process_priority = 1 # After the machine has moved.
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
	for part in [_module, _joints, _bones]:
		if is_instance_valid(part):
			part.queue_free()


func _process(delta: float) -> void:
	_age += delta
	_grown += delta
	kick = move_toward(kick, 0.0, delta * 3.0)
	_module.visible = not arms.hidden()
	# Comes out with a jump, sways a little, sinks when it fires.
	var size := 1.0 if _grown > 0.5 else maxf(0.05, 1.0 - pow(1.0 - _grown * 2.0, 2.0) * cos(_grown * 11.0))
	var spots: Array = SPOTS[arms.glyph()][0 if _side < 0.0 else 1]
	var sway := Vector3.UP * (0.02 * sin(_age * 2.3) - 0.16 * kick * kick)
	var spot: Vector3 = spots[0] + sway
	var body: Transform3D = arms.body()
	_module.transform = body * Transform3D(Basis.from_scale(Vector3.ONE * size), spot)
	_hold(spots, body * (spots[1] + sway * 0.5), body * (spot - Vector3.UP * FOOT))
	_module.material_override.set_shader_parameter(&"strike", clampf(maxf(kick, 1.0 - _grown * 2.0), 0.0, 1.0))
	_pose(delta)


## The arm: from the joint on the stroke, which moves with the machine, over the elbow to the foot of the module.
func _hold(spots: Array, elbow: Vector3, foot: Vector3) -> void:
	if not is_instance_valid(_stroke) or _stroke.name != spots[2] or not arms.wears(_stroke):
		_stroke = arms.stroke(spots[2])
	_joints.visible = _module.visible and _stroke != null
	_bones.visible = _joints.visible
	if not _joints.visible:
		return
	var there: Transform3D = arms.pilot.global_transform.affine_inverse() * _stroke.global_transform
	var root := there * (spots[3] as Vector3)
	_joints.multimesh.set_instance_transform(0, Transform3D(_along((there.basis * (spots[4] as Vector3)).normalized()), root))
	_joints.multimesh.set_instance_transform(1, Transform3D(_along((elbow - root).normalized()), elbow))
	_bones.multimesh.set_instance_transform(0, Transform3D(_along(elbow - root), root))
	_bones.multimesh.set_instance_transform(1, Transform3D(_along(foot - elbow), elbow))


## Y goes along `way` and is as long, the front looks at the player.
static func _along(way: Vector3) -> Basis:
	var across := way.cross(Vector3.BACK).normalized()
	return Basis(across, way, across.cross(way).normalized())


## Movement of its own.
func _pose(_delta: float) -> void:
	pass
