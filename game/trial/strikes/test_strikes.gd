extends SceneTree
## The great blows: whom they hit and when, who is pushed and held, that a giant stays, and that pools, time and the mech
## stay in order however many come.
## godot --headless --fixed-fps 60 --path game -s res://trial/strikes/test_strikes.gd

const Trial := preload("res://trial/trial.gd")
const Drone := preload("res://wave/drone.gd")
const Blows := preload("res://trial/strikes/blows.gd")
const FAR := 0.95 # Seconds after which every blow has arrived.
var bad := 0
var app: Node3D


## A great enemy: only its size counts here.
class Giant extends Node3D:
	const GIRTH := 1.6
	var hurt := 0

	func take_hit(amount: int) -> void:
		hurt += amount


func _initialize() -> void:
	_run.call_deferred()


func check(good: bool, what: String) -> void:
	if not good:
		bad += 1
		push_error("FAILED: " + what)


func play(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		app.run.left = 99.0
		app.run.hp = app.run.max_hp
		await physics_frame


func open(mech: String) -> void:
	Trial.mech = mech
	app = load("res://trial/trial.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await play(0.1)
	app.waves.dry_up()
	app.pilot.fire_interval = 9999.0
	app.pilot.global_position = Vector3(0, 0, 8)
	await play(0.1)


func close() -> void:
	app.queue_free()
	await process_frame
	await process_frame


## One that stands where it is put.
func foe(at: Vector3, health := 50) -> Drone:
	var drone := Drone.new()
	app.waves.add_child(drone)
	drone.global_position = at
	drone.deploy(false, 0.0, false)
	drone.attune("", health)
	drone.add_to_group(&"mobs")
	return drone


func clear() -> void:
	for mob in get_nodes_in_group(&"mobs"):
		mob.free()


func _run() -> void:
	seed(5)
	await open("車")
	var strikes: Node3D = app.strikes
	for element: String in strikes.LIST:
		var plan: Dictionary = strikes.LIST[element]
		var middle := Vector3(-2, 0, -4)
		var near := foe(middle + Vector3(2.0, 0, 0))
		var away := foe(middle + Vector3(-12, 0, -9))
		var weak := foe(middle + Vector3(2.4, 0, 0.8), 1)
		var stood := near.position
		var count: int = strikes.strike(element, middle, Vector3.RIGHT)
		check(count == 2, "%s hits the two who stand there, not %d" % [element, count])
		check(near._hp == 50, element + " does no harm before the picture comes")
		var steps := 0
		while near._hp == 50 and steps < 60:
			await play(1.0 / 60.0)
			steps += 1
		check(steps / 60.0 < FAR, element + " arrives in time")
		await play(FAR)
		check(near._hp == 50 - plan.harm, element + " does the harm of the list")
		check(away._hp == 50, element + " spares who stands far away")
		check(not is_instance_valid(weak) or not weak.is_in_group(&"mobs"), element + " fells the weak one")
		var way := near.position - stood
		if plan.has("push"):
			check(absf(way.length() - plan.push) < 0.3 and way.x > 0.0, "%s pushes him %.1f metres, not %.1f" % [element, plan.push, way.length()])
		else:
			check(way.length() < 0.05, element + " does not push")
		clear()
	# Thorns hold him while he wants to walk, then he may go on.
	var held := foe(Vector3(2, 0, 0))
	strikes.strike("木", Vector3.ZERO)
	await play(0.4)
	var place := held.position
	for i in 30:
		held.position += Vector3(0.05, 0, 0)
		await play(1.0 / 60.0)
	check(held.position.distance_to(place) < 0.1, "thorns hold")
	await play(1.2)
	place = held.position
	held.position += Vector3(1, 0, 0)
	await play(0.1)
	check(held.position.distance_to(place) > 0.9, "and let go")
	clear()
	# A giant takes the harm where he stands, and is hit as soon as his edge is inside.
	var giant := Giant.new()
	app.waves.add_child(giant)
	giant.add_to_group(&"mobs")
	giant.global_position = Vector3(5.8, 0, 0)
	check(strikes.strike("土", Vector3.ZERO) == 1, "a giant is wide")
	await play(FAR)
	check(giant.hurt == strikes.LIST["土"].harm and giant.position == Vector3(5.8, 0, 0), "a giant stays")
	clear()
	# On the edge of the board nobody falls off, and the densest place is found.
	foe(Vector3(19.5, 0, 0))
	strikes.strike("水", Vector3(12, 0, 0), Vector3.RIGHT)
	await play(1.2)
	check(get_first_node_in_group(&"mobs").position.x <= Trial.EDGE, "nobody is pushed off the board")
	for i in 5:
		foe(Vector3(-8 + i * 0.6, 0, 3))
	check(strikes.densest(Vector3.ZERO, 13.0, 4.0).x < -5.0, "the rain finds the crowd")
	clear()
	# Many at once: no node more, time runs as before.
	for i in 20:
		foe(Vector3(i % 5 * 2 - 4, 0, i / 5 * 2 - 4), 999)
	var nodes: int = app.arena.get_child_count() + strikes.art.get_child_count()
	for i in 30:
		strikes.strike(strikes.LIST.keys()[i % 5], Vector3.ZERO, Vector3.RIGHT.rotated(Vector3.UP, i))
		strikes.land(Vector3(3, 0, 0), 3.0, Color.ORANGE, 0.1)
		await play(0.05)
	check(app.arena.get_child_count() + strikes.art.get_child_count() == nodes, "a blow makes no nodes")
	await play(1.5)
	check(Engine.time_scale == 1.0, "the short stop ends")
	check(strikes._due.is_empty() and strikes._slides.is_empty() and strikes.art._beats.is_empty(), "nothing is left over")
	strikes.art.stopper.stop()
	clear()
	await close()
	check(Engine.time_scale == 1.0, "also when the game is left in that moment")
	# The mech wears what it gets, one after the other, and shoots with it.
	for mech: String in Trial.INTERVALS:
		await open(mech)
		strikes = app.strikes
		check(app.weapon.dyes.is_empty(), mech + " begins without an element")
		for i in 8:
			strikes.arm(strikes.LIST.keys()[i % 5])
			await play(0.1)
		check(strikes.worn.size() == 5 and strikes.worn["火"].level == 2, mech + " carries all five")
		check(app.weapon.dyes.size() == 5, mech + " shoots in five colours")
		check(strikes.gear._parts.size() >= 5, mech + " has grown parts")
		await play(1.0)
		check(app.chassis.scale.is_equal_approx(Vector3.ONE), mech + " stands as before")
		for i in 5:
			foe(app.pilot.global_position + Vector3(2.5, 0, 0).rotated(Vector3.UP, i), 30)
		app.pilot.fire_interval = 0.1
		await play(1.5)
		check(get_nodes_in_group(&"mobs").any(func(mob: Node) -> bool: return mob._hp < 30), mech + " fights")
		await close()
	print("test_strikes: ", "ok" if bad == 0 else "%d failed" % bad)
	quit(mini(bad, 1))
