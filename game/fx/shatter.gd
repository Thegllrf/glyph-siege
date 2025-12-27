extends Node3D
## Enemies die as writing: the strokes are the machine, so it breaks into them. The long ones snap in two. The plates of
## lacquer fly the way of the blow with glowing ends, strike the board and burn away.
## Add one to the arena at the start of a game. It also prepares the materials of all other effects.

const Stage := preload("res://fx/stage.gd")
const Army := preload("res://foes/army.gd")
const LIFE := 0.95
const SIZE := 0.68 # Half the height of an enemy that is not in foes/army.gd.
const WIDTH := 0.31 # Of a plate, for a character of that size.
const SNAP := 2.3 # A stroke longer than so many widths breaks in the middle.
const ELEMENTS := ["metal", "wood", "water", "fire", "earth"] # As in common.gdshaderinc. The plain enemy sprays embers.
const RARE := ["奶奶", "熙", "区", "雨", "鸡"]
## Strokes as start and end in a square from -1 to 1. Folds are two strokes.
const STROKES := {
	"尸": [-0.6, 0.9, 0.7, 0.9, 0.7, 0.9, 0.7, 0.2, -0.6, 0.2, 0.7, 0.2, -0.6, 0.9, -0.9, -1.0],
	"口": [-0.8, 0.8, 0.8, 0.8, 0.8, 0.8, 0.8, -0.8, -0.8, -0.8, 0.8, -0.8, -0.8, 0.8, -0.8, -0.8],
	"死": [-1.0, 0.95, 1.0, 0.95, -0.5, 0.95, -0.95, 0.0, -0.5, 0.45, -0.05, 0.4, -0.05, 0.4, -0.8, -1.0, 0.95, 0.35, 0.25, 0.0, 0.25, 0.5, 0.25, -0.8, 0.25, -0.8, 1.0, -0.8],
	"刀": [-0.9, 0.8, 0.8, 0.8, 0.8, 0.8, 0.6, -0.9, 0.6, -0.9, 0.2, -0.7, -0.05, 0.8, -0.9, -0.9],
	"甲": [-0.8, 0.9, 0.8, 0.9, -0.8, 0.9, -0.8, -0.2, 0.8, 0.9, 0.8, -0.2, -0.8, 0.35, 0.8, 0.35, -0.8, -0.2, 0.8, -0.2, 0.0, 0.9, 0.0, -1.0],
	"弩": [-0.7, 0.95, -0.35, 0.3, -0.05, 0.7, -0.95, 0.3, 0.05, 0.9, 0.8, 0.9, 0.8, 0.9, 0.1, 0.2, 0.2, 0.8, 0.95, 0.2, -0.7, -0.05, 0.6, -0.05, -0.7, -0.4, 0.7, -0.4, 0.7, -0.4, 0.4, -1.0],
	"砲": [-1.0, 0.8, -0.2, 0.8, -0.6, 0.8, -1.0, -0.2, -0.75, -0.1, -0.75, -0.8, -0.75, -0.8, -0.25, -0.8, 0.25, 0.95, 0.0, 0.4, 0.2, 0.6, 0.95, 0.6, 0.95, 0.6, 0.85, -0.2, 0.2, 0.2, 0.2, -0.85, 0.2, -0.85, 1.0, -0.8],
	"冲": [-0.95, 0.75, -0.65, 0.4, -0.95, -0.8, -0.6, -0.1, -0.3, 0.45, 0.9, 0.45, -0.3, 0.45, -0.3, -0.2, 0.9, 0.45, 0.9, -0.2, -0.3, -0.2, 0.9, -0.2, 0.3, 1.0, 0.3, -1.0],
	"金": [0.0, 1.0, -1.0, 0.35, 0.0, 1.0, 1.0, 0.35, -0.45, 0.3, 0.45, 0.3, -0.7, -0.1, 0.7, -0.1, 0.0, 0.3, 0.0, -0.85, -0.55, -0.3, -0.35, -0.65, 0.55, -0.3, 0.35, -0.65, -0.95, -0.9, 0.95, -0.9],
	"木": [-0.9, 0.35, 0.9, 0.35, 0.0, 1.0, 0.0, -1.0, 0.0, 0.3, -0.95, -0.75, 0.0, 0.3, 0.95, -0.75],
	"水": [0.0, 1.0, 0.0, -0.95, -0.9, 0.4, -0.3, 0.4, -0.3, 0.4, -0.95, -0.65, 0.85, 0.7, 0.15, 0.2, 0.15, 0.2, 1.0, -0.75],
	"火": [-0.55, 0.6, -0.85, 0.05, 0.85, 0.65, 0.45, 0.15, 0.0, 1.0, -0.05, 0.0, -0.05, 0.0, -1.0, -1.0, 0.0, 0.0, 1.0, -1.0],
	"土": [-0.7, 0.25, 0.7, 0.25, 0.0, 0.95, 0.0, -0.8, -1.0, -0.85, 1.0, -0.85],
	"炎": [-0.5, 0.85, -0.7, 0.5, 0.65, 0.85, 0.4, 0.5, 0.0, 1.0, -0.65, 0.1, 0.0, 0.45, 0.7, 0.1, -0.55, -0.15, -0.8, -0.5, 0.75, -0.15, 0.45, -0.5, 0.0, 0.0, -0.95, -1.0, 0.0, -0.5, 0.95, -1.0],
	"森": [-0.7, 0.65, 0.7, 0.65, 0.0, 1.0, 0.0, 0.1, -0.05, 0.6, -0.7, 0.15, 0.05, 0.6, 0.7, 0.15, -0.95, -0.3, -0.1, -0.3, -0.5, 0.0, -0.5, -1.0, 0.1, -0.3, 0.95, -0.3, 0.5, 0.0, 0.5, -1.0, -0.5, -0.35, -0.95, -0.8, 0.5, -0.35, 0.95, -0.8],
	"將": [-0.4, 1.0, -0.4, -1.0, -0.9, 0.7, -0.9, 0.2, -0.9, 0.2, -0.4, 0.2, -0.95, -0.25, -0.4, -0.25, -0.75, -0.25, -0.95, -0.95, 0.45, 1.0, 0.0, 0.5, 0.35, 0.8, 0.9, 0.8, 0.9, 0.8, 0.1, 0.1, -0.05, -0.15, 1.0, -0.15, 0.6, 0.1, 0.6, -0.95, 0.15, -0.4, 0.35, -0.65],
	"龍": [-0.6, 1.0, -0.5, 0.8, -1.0, 0.65, -0.05, 0.65, -0.75, 0.55, -0.65, 0.35, -0.25, 0.55, -0.35, 0.35, -1.0, 0.25, -0.05, 0.25, -0.75, 0.1, -0.8, -1.0, -0.75, 0.1, -0.2, 0.1, -0.2, 0.1, -0.2, -0.9, -0.7, -0.25, -0.25, -0.25, -0.7, -0.55, -0.25, -0.55, 0.15, 1.0, 0.15, 0.35, 0.2, 0.75, 0.9, 0.75, 0.2, 0.45, 0.8, 0.45, 0.8, 0.45, 0.8, 0.15, 0.2, 0.2, 0.75, 0.2, 0.15, 0.2, 0.15, -0.9, 0.15, -0.9, 1.0, -0.9, 0.25, -0.1, 0.8, -0.1, 0.25, -0.35, 0.8, -0.35, 0.25, -0.6, 0.8, -0.6],
	"区": [-0.9, 0.9, 0.9, 0.9, -0.9, 0.9, -0.9, -0.9, -0.9, -0.9, 0.95, -0.9, 0.6, 0.6, -0.5, -0.5, -0.4, 0.5, 0.65, -0.5],
	"雨": [-1.0, 0.9, 1.0, 0.9, -0.85, 0.45, -0.85, -0.95, -0.85, 0.45, 0.85, 0.45, 0.85, 0.45, 0.85, -0.95, 0.0, 0.9, 0.0, -0.9, -0.5, 0.1, -0.3, -0.05, -0.5, -0.4, -0.3, -0.55, 0.3, 0.1, 0.5, -0.05, 0.3, -0.4, 0.5, -0.55],
	"鸡": [-0.95, 0.6, -0.2, 0.6, -0.2, 0.6, -0.95, -0.8, -0.85, 0.2, -0.15, -0.7, 0.4, 1.0, 0.2, 0.7, 0.1, 0.7, 0.85, 0.7, 0.85, 0.7, 0.8, 0.15, 0.1, 0.7, 0.1, -0.2, 0.1, -0.2, 0.95, -0.2, 0.95, -0.2, 0.8, -0.95, -0.05, -0.6, 0.65, -0.6],
}
## For characters without a list: the strokes of 永.
const ANY := [-0.15, 1.0, 0.1, 0.8, -0.35, 0.6, 0.05, 0.6, 0.05, 0.6, 0.05, -0.95, 0.05, -0.95, -0.25, -0.75, -0.95, 0.15, -0.3, 0.15, -0.3, 0.15, -0.95, -0.7, 0.75, 0.6, 0.2, 0.15, 0.1, 0.2, 1.0, -0.8]

var _stage: Stage


func _ready() -> void:
	_stage = Stage.of(self)


## at: the enemy on the ground. strength: 1 for a normal enemy, about 1.6 for an elite, 3 for a giant.
func burst(at: Vector3, glyph: String, strength: float) -> void:
	var strokes: Array = STROKES.get(glyph, ANY)
	var half := Vector2.ONE * SIZE * sqrt(strength)
	if Army.has(glyph): # It breaks where it stood.
		half = Army.mesh(glyph).get_meta(&"character") * (0.5 if strength < 2.0 else 0.5 * sqrt(strength))
	var look: String = "rare" if glyph in RARE else Army.LOOKS.get(glyph, "cinnabar")
	var away := Vector3.BACK.rotated(Vector3.UP, _stage.dice.randf() * TAU)
	if is_instance_valid(_stage.gunner) and _stage.gunner.is_inside_tree():
		away = at - _stage.gunner.global_position
	var width := WIDTH * sqrt(half.y / SIZE) * (0.8 if strokes.size() > 28 else 1.0)
	var centre := Vector3(at.x, half.y, at.z)
	for i in range(0, strokes.size(), 4):
		var from := Vector2(strokes[i], strokes[i + 1]) * half
		var to := Vector2(strokes[i + 2], strokes[i + 3]) * half
		if from.distance_to(to) > SNAP * width:
			var snap := from.lerp(to, _stage.dice.randf_range(0.38, 0.62))
			_plate(centre, from, snap, width, look, away)
			_plate(centre, to, snap, width, look, away)
		else:
			_plate(centre, from, to, width, look, away)
	var before: int = _stage.dye
	_stage.dye = 1 + ELEMENTS.find(look)
	_stage.spray(Stage.EMBER, centre, 8.0, 0.38, 8, away.normalized() * 0.9 + Vector3.UP * 0.6)
	_stage.dye = before


## `to` is the broken end.
func _plate(centre: Vector3, from: Vector2, to: Vector2, width: float, look: String, away: Vector3) -> void:
	var middle := (from + to) * 0.5
	_stage.stroke(centre, Vector3(middle.x, middle.y, (to - from).angle()), Vector2(from.distance_to(to) + 0.05, width), look,
		LIFE * _stage.dice.randf_range(0.8, 1.0), away)
