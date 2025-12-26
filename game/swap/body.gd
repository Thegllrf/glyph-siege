extends RefCounted
## A machine of the rack and how it folds up. First the weapons go in, then the limbs, then the
## plate with the character lies down on the hull and the hull sinks into the ground. It comes out
## the other way round. The strokes are not its business, see flight.gd.

const Strokes := preload("res://swap/strokes.gd")
const HULL := Vector2(0.0, 0.40) # When each step begins and ends.
const PLATE := Vector2(0.16, 0.46)
const LIMBS := Vector2(0.36, 0.76)
const WEAPONS := Vector2(0.62, 1.0)
const DEPTH := 2.8 # Metres. Nothing of a folded machine is above the ground.
const TWIST := 0.9 # It turns while it sinks.
const LID := 1.35 # How far the plate lies down.
const PACKED := 0.72 # Size of the folded hull.
# When folded: the step, how far a part has moved, the axis and the angle of its turn, its size.
# In the frame of the part above it. A name without L and R is the left one, the right one mirrors it.
const FOLDS := {
	"車": {
		"Wheel": [LIMBS, Vector3(1.7, 0.2, 0.3), Vector3.BACK, 1.5, 0.75],
		"Arm": [LIMBS, Vector3(1.5, -1.6, 0.0), Vector3.BACK, 2.0, 0.4],
		"Rail": [WEAPONS, Vector3.ZERO, Vector3.BACK, 0.9, 0.12],
		"Fin": [WEAPONS, Vector3(0.4, -0.5, 0.6), Vector3.BACK, -1.2, 0.3],
		"Jet": [WEAPONS, Vector3(0.0, 0.0, 1.0), Vector3.BACK, 0.0, 0.3],
	},
	"馬": {
		"LegL": [LIMBS, Vector3(-0.3, 0.5, 0.4), Vector3(0.77, 0.0, 0.64), 1.3, 0.6],
		"LegR": [LIMBS, Vector3(-0.5, 0.5, 0.3), Vector3(0.77, 0.0, 0.64), 1.3, 0.6],
		"ShinL": [LIMBS, Vector3.ZERO, Vector3(0.77, 0.0, 0.64), -2.3, 0.8],
		"ShinR": [LIMBS, Vector3.ZERO, Vector3(0.77, 0.0, 0.64), -2.3, 0.8],
		"Shin_7": [LIMBS, Vector3.ZERO, Vector3(0.77, 0.0, 0.64), -2.4, 0.05],
		"Shin_8": [LIMBS, Vector3.ZERO, Vector3(0.77, 0.0, 0.64), -2.4, 0.05],
		"ArmL": [LIMBS, Vector3(0.0, -1.4, -0.6), Vector3.UP, 2.2, 0.5],
		"ArmR": [LIMBS, Vector3(0.6, -1.2, -0.6), Vector3.UP, -1.5, 0.4],
		"RailL": [WEAPONS, Vector3.ZERO, Vector3.UP, 0.0, 0.2],
		"Head": [WEAPONS, Vector3(0.4, -1.6, -0.4), Vector3(0.77, 0.0, 0.64), 1.5, 0.45],
		"FinL": [WEAPONS, Vector3(0.0, -1.4, 0.0), Vector3.BACK, 1.0, 0.25],
		"FinR": [WEAPONS, Vector3(0.0, -0.8, 0.0), Vector3.BACK, 1.0, 0.25],
		"Jet_1": [WEAPONS, Vector3.ZERO, Vector3.UP, 0.0, 0.1],
		"Jet_2": [WEAPONS, Vector3.ZERO, Vector3.UP, 0.0, 0.1],
	},
	"炮": {
		"Track": [LIMBS, Vector3(1.4, 0.5, 0.4), Vector3.BACK, 1.5, 0.75],
		"Head": [LIMBS, Vector3(0.0, -2.6, 1.0), Vector3.UP, -2.4, 0.6],
		"RailR": [WEAPONS, Vector3.ZERO, Vector3.UP, 0.0, 0.25],
		"RailL": [WEAPONS, Vector3(0.9, -1.8, 0.6), Vector3.UP, 1.2, 0.4],
		"Fin": [WEAPONS, Vector3(0.9, 0.3, 1.2), Vector3.RIGHT, -1.6, 0.4],
	},
	"象": {
		"ArmL": [LIMBS, Vector3(0.7, 0.5, -0.4), Vector3(0.719, 0.0, -0.695), -1.4, 0.65],
		"ForeL": [LIMBS, Vector3.ZERO, Vector3(0.719, 0.0, -0.695), 2.4, 0.9],
		"ArmR": [LIMBS, Vector3(-0.4, 0.5, -0.6), Vector3(0.719, 0.0, -0.695), -1.4, 0.65],
		"ForeR": [LIMBS, Vector3.ZERO, Vector3(0.719, 0.0, -0.695), 2.4, 0.9],
		"LegL": [LIMBS, Vector3(0.0, 0.5, 0.9), Vector3(0.719, 0.0, -0.695), 1.4, 0.65],
		"ShinL": [LIMBS, Vector3.ZERO, Vector3(0.719, 0.0, -0.695), -2.4, 0.9],
		"LegR": [LIMBS, Vector3(-0.9, 0.5, 0.2), Vector3(0.719, 0.0, -0.695), 1.4, 0.65],
		"ShinR": [LIMBS, Vector3.ZERO, Vector3(0.719, 0.0, -0.695), -2.4, 0.9],
		"Head": [LIMBS, Vector3(0.9, -2.0, -0.6), Vector3.RIGHT, 0.9, 0.5],
		"Trunk_1": [WEAPONS, Vector3.ZERO, Vector3.BACK, -1.2, 0.9],
		"Trunk_2": [WEAPONS, Vector3.ZERO, Vector3.BACK, -2.1, 0.9],
		"Trunk_3": [WEAPONS, Vector3.ZERO, Vector3.BACK, -2.1, 0.9],
		"FinL": [WEAPONS, Vector3(0.6, -1.0, -0.2), Vector3.UP, -1.5, 0.35],
		"FinR": [WEAPONS, Vector3(-0.6, -1.0, -0.2), Vector3.UP, 1.5, 0.35],
		"Tail": [WEAPONS, Vector3.ZERO, Vector3.RIGHT, 1.5, 0.3],
	},
}

var unit: Node3D
var mount: Node3D
var armor: MeshInstance3D
var cart: Node3D
var drive: Node
var strokes: Array[MeshInstance3D] = []
var homes: Array[Transform3D] = [] ## Where each stroke belongs now, seen from the pilot.
var plate := Transform3D.IDENTITY ## The armour as it is folded now, seen from the pilot.
var amount := 1.0 ## 1: ready, 0: in the ground.
var wait := 0.0 ## Seconds until it comes out.
var moving := false

var _parts: Array[Node3D] = [] # The armour, the cart, those of FOLDS, the strokes.
var _rules: Array[Array] = []
var _saved: Array[Transform3D] = []


func _init(text: String, model: Node3D) -> void:
	unit = model
	mount = unit.get_node("Chassis")
	armor = mount.get_node("Armor")
	cart = armor.get_node("Cart")
	drive = unit.drive
	strokes = Strokes.own(armor)
	for stroke in strokes:
		Strokes.axis(stroke.mesh) # In advance. It takes a while.
	homes.resize(strokes.size())
	_parts.assign([armor, cart])
	for part: Node3D in armor.find_children("*", "Node3D", true, false):
		var name_ := String(part.name)
		var rule: Array = FOLDS[text].get(name_, [])
		if not rule:
			rule = FOLDS[text].get(name_.trim_suffix("L").trim_suffix("R"), [])
			if rule and name_.ends_with("R"):
				rule = [rule[0], rule[1] * Vector3(-1.0, 1.0, 1.0), rule[2] * Vector3(1.0, -1.0, -1.0), rule[3], rule[4]]
		if rule:
			_parts.append(part)
			_rules.append(rule)
	_parts.append_array(strokes)


func show(on: bool) -> void:
	unit.visible = on
	unit.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED


## From now on step() moves it, not the engine.
func start() -> void:
	moving = true
	drive.set_process(false)


func step(delta: float) -> void:
	_restore()
	drive.call(&"_process", delta)
	for part in _parts:
		_saved.append(part.transform)
	var upright := mount.transform * armor.transform
	for i in strokes.size():
		homes[i] = upright * strokes[i].transform
	_fold()
	plate = unit.transform * mount.transform * armor.transform


func finish() -> void:
	_restore()
	unit.transform = Transform3D.IDENTITY
	for stroke in strokes:
		stroke.show()
	drive.packed = false
	drive.set_process(true)
	moving = false


# The drive expects every part where it left it.
func _restore() -> void:
	for i in _saved.size():
		_parts[i].transform = _saved[i]
	_saved.clear()


func _fold() -> void:
	var sunk := 1.0 - _soft(HULL)
	unit.transform = Transform3D(Basis(Vector3.UP, TWIST * sunk), Vector3.DOWN * DEPTH * sunk)
	var hinge := cart.position
	var lid := Transform3D(Basis(Vector3.RIGHT, -LID * (1.0 - _soft(PLATE))), hinge).translated_local(-hinge)
	armor.transform *= lid
	cart.transform = lid.affine_inverse() * cart.transform.scaled_local(Vector3.ONE * lerpf(PACKED, 1.0, _soft(PLATE)))
	for i in _rules.size():
		var rule := _rules[i]
		var part := _parts[i + 2]
		var away := 1.0 - _hard(rule[0])
		part.transform = Transform3D(Basis(rule[2].normalized(), rule[3] * away), part.position + rule[1] * away) \
			* Transform3D(part.basis.scaled_local(Vector3.ONE * lerpf(1.0, rule[4], away)), Vector3.ZERO)


func _soft(step_: Vector2) -> float:
	return smoothstep(step_.x, step_.y, amount)


# Goes a little too far and comes back.
func _hard(step_: Vector2) -> float:
	var t := clampf((amount - step_.x) / (step_.y - step_.x), 0.0, 1.0) - 1.0
	return 1.0 + 2.3 * t * t * t + 1.3 * t * t
