extends "res://checks/play_round.gd"
## The bots of checks/play_round.gd with a hand on the mouse. They walk and shop as always.
## --aim=auto     automatic aiming, the same game as play_round.gd
## --aim=near     points at the nearest enemy, as the automatic does, but like a human: late and roughly
## --aim=dense    looks for the place where a shot hits most, also like a human
## --aim=perfect  the same without delay and error, the most that aiming can give
## godot --headless --fixed-fps 60 --path game -s res://aim/play_by_hand.gd -- --aim=dense --duration=480 --bot=guard --seed=1

const Aim := preload("res://aim/aim.gd")
const REACTION := Vector2(0.18, 0.32) # Seconds between two decisions.
const ERROR := 0.45 # Metres, how far beside its goal the hand points.
const SPEED := 28.0 # Metres a second, how fast the pointer crosses the board.

var aiming := "auto"
var dice := RandomNumberGenerator.new() # Its own, so that the feet do what they always do.
var goal: Node3D
var slip := Vector3.ZERO
var pointer := Vector3.ZERO
var wait := 0.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--aim="):
			aiming = arg.get_slice("=", 1)
		elif arg.begins_with("--seed="):
			dice.seed = int(arg.get_slice("=", 1)) + 1000
	super()


func _process(delta: float) -> bool:
	var done := super(delta)
	if done or not is_instance_valid(pilot) or retried:
		return done
	Aim.manual = aiming != "auto"
	if Aim.manual and not paused:
		_point(1.0 / 60.0)
	return false


func _point(delta: float) -> void:
	var here := pilot.global_position * Vector3(1, 0, 1)
	var sharp := aiming == "perfect"
	wait -= delta
	if wait <= 0.0 or not is_instance_valid(goal) or not goal.is_in_group("mobs"):
		if wait <= 0.0 or sharp:
			wait = 0.0 if sharp else dice.randf_range(REACTION.x, REACTION.y)
			goal = _best(here)
			slip = Vector3.ZERO if sharp else Vector3(dice.randfn(0.0, ERROR), 0, dice.randfn(0.0, ERROR))
	if is_instance_valid(goal) and goal.is_in_group("mobs"):
		var to := goal.global_position * Vector3(1, 0, 1) + slip
		pointer = to if sharp else pointer.move_toward(to, SPEED * delta)
	var way := pointer - here
	Aim.hand = Vector2(way.x, way.z)
	Aim.far = maxf(0.01, way.length())
	Aim.trigger = goal != null


func _best(here: Vector3) -> Node3D:
	var foes: Array[Node3D] = []
	for mob: Node in get_nodes_in_group("mobs"):
		if mob is Node3D and not mob.is_queued_for_deletion() and _flat(mob, here).length() <= 16.0:
			foes.append(mob)
	foes.sort_custom(func(a: Node3D, b: Node3D) -> bool: return _flat(a, here).length() < _flat(b, here).length())
	if foes.is_empty():
		return null
	if aiming == "near" or run.chassis == "象" and _flat(foes[0], here).length() > 6.0:
		return foes[0]
	var best := foes[0]
	var most := -1.0
	for foe in foes.slice(0, 24):
		var way := _flat(foe, here).normalized()
		var mark: Dictionary = {}
		Aim.far = _flat(foe, here).length()
		mark = weapon.mark(here, way)
		var limit: int = {"車": 4 if weapon._upgraded else 2, "馬": 2, "炮": 8 if weapon._upgraded else 5}.get(run.chassis, 99)
		if run.chassis != "象":
			limit += weapon.pierce
		var count := 0
		var first := INF
		for other in foes:
			var off := _flat(other, here)
			var hit := false
			if mark.radius > 0.0:
				hit = other.global_position.distance_to(mark.center) <= mark.radius
			else:
				var along := off.dot(way)
				hit = along > 0.0 and absf(off.dot(way.cross(Vector3.UP))) <= mark.wide
			if hit:
				count += 1
				first = minf(first, off.length())
		# As many as possible, and of two crowds the closer one: it is the one that bites.
		var worth := mini(count, limit) - 0.15 * first
		if worth > most:
			most = worth
			best = foe
	return best


func _flat(mob: Node3D, here: Vector3) -> Vector3:
	return (mob.global_position - here) * Vector3(1, 0, 1)
