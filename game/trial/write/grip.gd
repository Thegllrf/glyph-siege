extends Node
## Holds enemies where they stand and throws them back. After the enemies have moved, so that they really stand.

const Board := preload("res://wave/board.gd")
const Bond := preload("res://trial/bond.gd")
const THROW := 0.2 # Seconds a throw takes.

var held := {} # Enemy: [place, seconds left].
var _thrown := {} # Enemy: [speed, seconds left].


func _init() -> void:
	process_physics_priority = 10


func hold(mobs: Array, seconds: float) -> void:
	for mob: Node3D in mobs:
		if _light(mob):
			held[mob] = [mob.position, maxf(seconds, held[mob][1] if held.has(mob) else 0.0)]


func push(mobs: Array, from: Vector3, metres: float) -> void:
	for mob: Node3D in mobs:
		if _light(mob):
			var away := (mob.global_position - from) * Vector3(1, 0, 1)
			_thrown[mob] = [(away.normalized() if away else Vector3.RIGHT) * metres / THROW, THROW]


func clear() -> void:
	for mob: Variant in held:
		if is_instance_valid(mob):
			Bond.free_(mob)
	held.clear()
	_thrown.clear()


func _physics_process(delta: float) -> void:
	for mob: Variant in _thrown.keys():
		var flight: Array = _thrown[mob]
		flight[1] -= delta
		if not is_instance_valid(mob) or not _light(mob) or flight[1] <= 0.0:
			_thrown.erase(mob)
			continue
		var to: Vector3 = mob.position + flight[0] * delta
		mob.position = Vector3(clampf(to.x, -Board.edge, Board.edge), to.y, clampf(to.z, -Board.edge, Board.edge))
		if held.has(mob):
			held[mob][0] = mob.position
	for mob: Variant in held.keys():
		var grip: Array = held[mob]
		grip[1] -= delta
		if not is_instance_valid(mob) or not _light(mob) or grip[1] <= 0.0:
			held.erase(mob)
			if is_instance_valid(mob) and _light(mob):
				Bond.free_(mob)
		else:
			mob.position = grip[0]
			Bond.tie(mob, Bond.ICE)


## Alive and no giant.
func _light(mob: Node3D) -> bool:
	return mob.is_in_group(&"mobs") and not &"GIRTH" in mob
