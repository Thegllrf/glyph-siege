extends RefCounted
## Shows that an enemy is held: all of it turns to ice or green. How hurt it is, figure.z, goes from 0 to 1 only; what
## is above that tells bone/army.gdshader what holds it. So the crowd needs no further value.

const ICE := 2.0
const GREEN := 4.0


## Again in every step as long as it lasts: the enemy itself lets the value sink.
static func tie(mob: Node3D, kind: float) -> void:
	if &"figure" in mob:
		mob.figure.z = kind + minf(_hurt(mob.figure.z), 0.99)


static func free_(mob: Node3D) -> void:
	if &"figure" in mob:
		mob.figure.z = _hurt(mob.figure.z)


static func _hurt(value: float) -> float:
	return value if value <= 1.0 else maxf(0.0, value - (GREEN if value > 3.2 else ICE))
