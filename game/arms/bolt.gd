extends "res://arms/arm.gd"
## 雷, the lightning rod: from time to time it strikes where the enemies stand closest together. Then the
## lightning jumps on, at last it is a storm over several groups.

const REACH := 11.0
const JUMP := 5.0
const AFTER := 0.7 # Share of the damage after a jump.
const CHARGE := 0.16 # Seconds in which the rod lights up before the first strike.
const BEAT := 0.13 # Between the strikes of a storm.
const SKY := 10.0

var _wait := 1.0
var _due: Array[Array] = [] # Seconds left and place.


func _label(at: int) -> String:
	return "rod_%d" % at


func _physics_process(delta: float) -> void:
	for strike: Array in _due.duplicate():
		strike[0] -= delta
		if strike[0] <= 0.0:
			_due.erase(strike)
			_strike(strike[1])
	_wait -= delta
	if _wait > 0.0:
		return
	var spots := _groups(stats.strikes)
	if spots.is_empty():
		_wait = 0.15
		return
	_wait = stats.period
	kick = 1.0
	arms.cue.emit("arm_thunder")
	for i in spots.size():
		_due.append([CHARGE + BEAT * i, spots[i]])


## The middle of the densest groups, no two at the same place. Counted on a grid, so that it stays cheap
## with more than a hundred enemies.
func _groups(count: int) -> Array[Vector3]:
	var mobs: Array[Node3D] = arms.foes(arms.pilot.global_position, REACH)
	var cells := {}
	var size: float = stats.radius
	for mob in mobs:
		var cell := _cell(mob, size)
		cells[cell] = cells.get(cell, 0) + 1
	var ranked := []
	for mob in mobs:
		var cell := _cell(mob, size)
		var near := 0
		for x in 3:
			for y in 3:
				near += cells.get(cell + Vector2i(x - 1, y - 1), 0)
		ranked.append([near, mob])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var spots: Array[Vector3] = []
	for entry: Array in ranked:
		var at := _middle(entry[1].global_position, mobs, size)
		if spots.all(func(other: Vector3) -> bool: return other.distance_to(at) > size * 1.5):
			spots.append(at)
			if spots.size() == count:
				break
	return spots


func _cell(mob: Node3D, size: float) -> Vector2i:
	return Vector2i(floori(mob.global_position.x / size), floori(mob.global_position.z / size))


func _middle(center: Vector3, mobs: Array[Node3D], reach: float) -> Vector3:
	var sum := Vector3.ZERO
	var count := 0
	for mob in mobs:
		if arms.gap(center, mob) <= reach:
			sum += mob.global_position
			count += 1
	return sum / maxi(1, count) * Vector3(1, 0, 1)


func _strike(at: Vector3) -> void:
	var stage: Stage = arms.stage
	var tint: int = arms.dye()
	var sky := at + Vector3(randf_range(-1.6, 1.6), SKY, randf_range(-2.0, 0.0))
	arms.strike(0, sky, at + Vector3.UP * 0.1, 1.5, 0.34, tint)
	stage.dye = tint
	stage.decal(Stage.QUAKE, at, stats.radius * 1.111, 0.45)
	stage.spray(Stage.JADE, at + Vector3.UP * 0.3, 9.0, 0.35, 12, Vector3.UP)
	stage.flare(Stage.STAR, at + Vector3.UP * 0.6, 1.5, 0.2, Vector3.UP)
	stage.dye = 0
	stage.pulse(at + Vector3.UP * 2.0, Color("a8ffe6"), 3.5, stats.radius * 3.0, 0.2)
	var struck: Array[Node3D] = arms.foes(at, stats.radius)
	for mob in struck:
		if arms.standing(mob):
			arms.hit(mob, stats.share)
	if stats.chain:
		_jump(at, struck, tint)


## From the edge of the group to the next ones, one after the other.
func _jump(from: Vector3, struck: Array[Node3D], tint: int) -> void:
	for i in stats.chain:
		var next: Node3D
		var nearest := JUMP
		for mob: Node3D in arms.foes(from, JUMP):
			var gap: float = arms.gap(from, mob)
			if gap < nearest and not mob in struck:
				nearest = gap
				next = mob
		if not next:
			return
		struck.append(next)
		var to := next.global_position * Vector3(1, 0, 1)
		arms.strike(1, from + Vector3.UP * 0.8, to + Vector3.UP * 0.8, 0.75, 0.3, tint)
		arms.stage.flare(Stage.STAR, to + Vector3.UP * 0.8, 0.8, 0.2, Vector3.UP)
		arms.hit(next, stats.share * AFTER)
		from = to
