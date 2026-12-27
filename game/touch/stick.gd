extends RefCounted
## One thumb on the glass. The stick begins where the thumb lands and follows it, so that a new direction
## takes a short way only.

const REACH := 110.0 # The thumb is this far from the middle at full strength.

var finger := -1
var from := Vector2.ZERO
var at := Vector2.ZERO
var used := false


func grab(index: int, where: Vector2) -> void:
	finger = index
	from = where
	at = where
	used = true


func move(where: Vector2) -> void:
	at = where
	if at.distance_to(from) > REACH:
		from = at + (from - at).limit_length(REACH)


func release() -> void:
	finger = -1
	at = from


## Direction and strength, no longer than 1.
func pull() -> Vector2:
	return (at - from) / REACH
