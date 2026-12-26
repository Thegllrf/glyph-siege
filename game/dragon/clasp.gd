extends Node3D
## A link of the coil as a target of its own. It bleeds the dragon, and when it breaks the coil loses its hold.

signal bled(amount: int)
signal broken

const GIRTH := 0.8
var alive := true
var hp := 1
## The bot of checks/play_round.gd defends the core against whatever has it as its quarry.
var quarry: Node3D
var link := 0


func take_hit(amount: int) -> void:
	if not alive or amount <= 0:
		return
	var lost := mini(amount, hp)
	hp -= lost
	if hp == 0:
		leave()
		broken.emit()
	bled.emit(lost)


func leave() -> void:
	alive = false
	if is_in_group(&"mobs"):
		remove_from_group(&"mobs")
