extends RefCounted
## Finds the machine for a character: foes/army.gd has one mesh with one surface for each kind, in metres.
const Army := preload("res://foes/army.gd")


static func has(text: String) -> bool:
	return Army.has(text)


## The size of the character is the meta "character". Horns, legs and claws reach beyond it.
static func mesh(text: String) -> ArrayMesh:
	return Army.mesh(text)


## The node that carries it, with altitude, phase and sway like Factory.Hover.
static func mount(_text: String) -> Node3D:
	return Army.Trooper.new()
