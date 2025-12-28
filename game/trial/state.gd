extends Node
## What a short game knows about the mech and the time. audio/ears.gd listens to it under the name `run`.

signal hurt_feedback(blocked: bool)
signal ended(won: bool)

const GRACE := 1.0 # Seconds without damage after a hit.

var chassis := "車"
var hp := 8
var max_hp := 8
var shields := 0
var kills := 0
var clock := 0.0 # Seconds of fighting in the whole game.
var left := 0.0 # Seconds of this stage.
var number := 0 # Of the stage, from 1.
var bound := false # A great enemy stands: the stage goes on until it is down.
var invulnerable := 0.0
var flash := 0.0 # What is left of the red light after a hit.
var finished := false
var won := false


func hurt(amount: int) -> void:
	if finished or amount <= 0 or invulnerable > 0.0:
		return
	var blocked := shields > 0
	if blocked:
		shields -= 1
	else:
		hp = maxi(0, hp - amount)
	struck(blocked)
	if hp == 0:
		finish(false)


## The picture and the sound of a hit, and the moment without a second one. For rules without health too.
func struck(blocked := false) -> void:
	invulnerable = GRACE
	flash = 0.36
	hurt_feedback.emit(blocked)


func heal(amount: int) -> void:
	hp = mini(max_hp, hp + amount)


func finish(victory: bool) -> void:
	if not finished:
		finished = true
		won = victory
		ended.emit(victory)


func pass_time(delta: float) -> void:
	clock += delta
	left = maxf(0.0, left - delta)
	invulnerable = maxf(0.0, invulnerable - delta)
	flash = maxf(0.0, flash - delta)
