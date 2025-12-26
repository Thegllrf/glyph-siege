extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://ally/test_wing.gd

const Wing := preload("res://ally/wing.gd")
const SPEED := 7.2


class Target extends Node3D:
	var hits := 0
	var health := 1000000
	var victim: Node3D

	func take_hit(amount: int) -> void:
		hits += amount
		health -= amount
		if is_instance_valid(victim):
			victim.free()
		if health <= 0:
			remove_from_group(&"mobs")
			queue_free()


# Runs after the wingman and records where it is drawn.
class Eye extends Node:
	var wing: Node3D
	var last := 0.0
	var steps: Array[float] = []

	func _init() -> void:
		process_priority = 100

	func _process(_delta: float) -> void:
		var x: float = wing._rig.global_position.x
		steps.append(x-last)
		last = x


var failures := 0
var pilot: Node3D
var keep: Node3D
var wings: Array[Node3D] = []
var shots := 0
# Extremes since the last _fly().
var near := INF
var far := 0.0
var hub := INF
var rim := 0.0
var apart := INF
var edge := 0.0


func _initialize() -> void:
	_test.call_deferred()


func _check(result: bool, label: String) -> void:
	if not result:
		failures += 1
		push_error(label)


func _stage(count: int, at := Vector3.ZERO, core := false) -> void:
	pilot = Node3D.new()
	root.add_child(pilot)
	pilot.position = at
	if core:
		keep = Node3D.new()
		root.add_child(keep)
	for i in count:
		var wing := Wing.new()
		root.add_child(wing)
		wing.setup(pilot, keep)
		wing.shot.connect(func(_from: Vector3, _to: Vector3) -> void: shots += 1)
		wings.append(wing)


func _clear() -> void:
	for node in wings + get_nodes_in_group(&"mobs") + [pilot, keep]:
		if is_instance_valid(node):
			node.free()
	wings.clear()
	keep = null


func _target(at: Vector3) -> Target:
	var mob := Target.new()
	mob.position = at
	root.add_child(mob)
	mob.add_to_group(&"mobs")
	return mob


func _fly(seconds: float, direction := Vector3.ZERO) -> void:
	near = INF
	far = 0.0
	hub = INF
	rim = 0.0
	apart = INF
	edge = 0.0
	for i in roundi(seconds*60):
		if is_instance_valid(pilot):
			pilot.position = (pilot.position + direction.normalized()*SPEED/60).clamp(Vector3(-14,0,-14), Vector3(14,0,14))
		await physics_frame
		for wing in wings.filter(is_instance_valid):
			if is_instance_valid(pilot):
				near = minf(near, wing.position.distance_to(pilot.position))
				far = maxf(far, wing.position.distance_to(pilot.position))
			hub = minf(hub, wing.position.length())
			rim = maxf(rim, wing.position.length())
			edge = maxf(edge, maxf(absf(wing.position.x), absf(wing.position.z)))
			for peer in wings:
				if peer != wing:
					apart = minf(apart, wing.position.distance_to(peer.position))


func _test() -> void:
	await _follow()
	await _board()
	await _guard()
	await _smooth()
	await _damage()
	await _bodies()
	await _pause()
	await _leave()
	_clear()
	await process_frame
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "orphan nodes")
	print("Wing checks complete. Failures: ", failures)
	quit(1 if failures else 0)


func _follow() -> void:
	_stage(1)
	var wing := wings[0]
	_check(not wing.is_in_group(&"mobs") and not wing.has_method(&"take_hit"), "invulnerable")
	await _fly(1.0)
	_check(near > 2.0 and far < 3.0, "beside a pilot who stands still")
	await _fly(1.5, Vector3.RIGHT)
	_check(wing.position.x < pilot.position.x and far < 5.0, "trails a moving pilot")
	for direction: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3(1,0,1), Vector3.LEFT, Vector3(1,0,-1)]:
		await _fly(.7, direction)
		_check(near > 1.4 and far < 5.0, "keeps clear of the pilot in a turn, %.2f to %.2f" % [near, far])
	await _fly(1.0)
	_check(wing.position.distance_to(pilot.position) < 3.0, "catches up")
	_clear()
	# The same path gives the same flight.
	var ends: Array[Vector3] = []
	for i in 2:
		_stage(1)
		await _fly(.5, Vector3.RIGHT)
		await _fly(.5, Vector3(-1,0,1))
		ends.append(wings[0].position)
		_clear()
	_check(ends[0] == ends[1], "deterministic")
	_stage(0, Vector3(5,0,5))
	wings.append(Wing.new())
	wings[0].setup(pilot, null)
	root.add_child(wings[0])
	await _fly(.1)
	_check(near > 2.0 and far < 3.0, "set up before it enters the tree")
	_clear()


func _board() -> void:
	for corner: Vector3 in [Vector3(14,0,14), Vector3(-14,0,14), Vector3(14,0,-14), Vector3(-14,0,-14)]:
		_stage(2, corner)
		_check(maxf(absf(wings[1].position.x), absf(wings[1].position.z)) <= 14.0, "starts on the board")
		await _fly(1.0)
		_check(near > 1.4 and edge <= 14.0, "in a corner")
		await _fly(1.0, -corner)
		await _fly(1.5, corner)
		_check(near > 1.4 and edge <= 14.0, "back into a corner, %.2f and %.2f" % [near, edge])
		_clear()


func _guard() -> void:
	_stage(1, Vector3(9,0,3), true)
	var wing := wings[0]
	await _fly(.5)
	wing.guard = true
	await _fly(2.0)
	var angle := 0.0
	var last := wing.position
	for i in 13:
		await _fly(1.0, Vector3.LEFT if i%2 else Vector3.RIGHT)
		_check(hub > 4.2 and rim < 4.8, "circles the core, %.2f to %.2f" % [hub, rim])
		angle += last.signed_angle_to(wing.position, Vector3.UP)
		last = wing.position
	_check(absf(angle) > TAU, "goes all the way round")
	wing.guard = false
	await _fly(2.0)
	_check(wing.position.distance_to(pilot.position) < 3.0, "returns to the pilot")
	pilot.position = Vector3(9,0,.3) # The core is then exactly between the wingman and its next place.
	await _fly(3.0)
	pilot.position.x = -9
	await _fly(3.0)
	_check(hub > 2.0 and wing.position.distance_to(pilot.position) < 3.0, "flies round the core, %.2f" % hub)
	keep.free()
	wing.guard = true
	await _fly(1.0, Vector3.LEFT)
	_check(far < 5.0, "follows when there is no core")
	_clear()


# Two pictures per physics step, as on a 120 Hz screen.
func _smooth() -> void:
	_stage(1, Vector3(-13,0,0))
	Engine.physics_ticks_per_second = 30
	var eye := Eye.new()
	eye.wing = wings[0]
	root.add_child(eye)
	for i in 150:
		pilot.position.x += .1
		await physics_frame
	var steady := eye.steps.slice(-20)
	_check(steady.max()-steady.min() < .001 and absf(steady[0]-.05) < .001, "even steps on a fast screen")
	eye.free()
	Engine.physics_ticks_per_second = 60
	_clear()


func _damage() -> void:
	_stage(1)
	var mob := _target(Vector3(5,0,0))
	var other := _target(Vector3(8,0,0))
	shots = 0
	await _fly(20.0)
	print("Damage per second: ", mob.hits/20.0)
	_check(mob.hits >= 19 and mob.hits <= 21 and shots == mob.hits and other.hits == 0, "one hit a second on the nearest")
	var wing := wings[0]
	wing._shoot()
	_check(wing._sight.dot((mob.position - wing.position).normalized()) > .999, "the gun points at its target")
	wing._process(1.0/60)
	_check(wing._flash.visible and wing._light.visible, "light at the mouth of the gun")
	mob.hits -= 1
	shots -= 1
	for i in 30:
		wing._process(1.0/60)
	_check(not wing._flash.visible and not wing._light.visible and wing._kick == 0.0, "the gun is back in place")
	wing._cooldown -= wing.PERIOD
	mob.position = wings[0].position + Vector3(0,0,9.2)
	other.position = mob.position
	await _fly(3.0)
	_check(shots == mob.hits, "out of range")
	mob.position = wings[0].position + Vector3(0,0,8.8)
	var before := mob.hits
	await _fly(.2)
	_check(mob.hits == before + 1, "in range again")
	mob.position = wings[0].position # Straight below the muzzle.
	await _fly(1.0)
	wings[0]._glow = 1e-9 # The last picture of a streak, with no length left.
	wings[0]._process(0.0)
	_clear()


func _bodies() -> void:
	_stage(2)
	await _fly(.6) # Ready to fire in the next step, while the dead one is still in the group.
	var dead := _target(Vector3(1,0,0))
	dead.queue_free()
	var frail := _target(Vector3(2,0,2))
	frail.health = 2
	frail.victim = _target(Vector3(3,0,3)) # Freed inside the first hit, in the same step.
	shots = 0
	await _fly(4.0)
	_check(shots == 2 and not is_instance_valid(frail), "no shot at dead or freed enemies, %d" % shots)
	_clear()
	_stage(2, Vector3.ZERO, true)
	for direction: Vector3 in [Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3.LEFT, Vector3.FORWARD]:
		await _fly(1.0, direction)
		_check(apart > .6 and near > 1.4, "two keep apart, %.2f" % apart)
	await _fly(1.0)
	_check(apart > 1.4, "two side by side, %.2f" % apart)
	wings[1].position = wings[0].position
	await _fly(.05)
	_check(wings[1].position.distance_to(wings[0].position) > .5, "two in one place part at once")
	for wing in wings:
		wing.guard = true
	await _fly(3.0)
	await _fly(1.0)
	_check(apart > 8.0, "two guard opposite sides, %.2f" % apart)
	_check(wings[0]._rig.get_child(1).mesh == wings[1]._rig.get_child(1).mesh, "shared mesh")
	_clear()


func _pause() -> void:
	_stage(1)
	var mob := _target(Vector3(4,0,0))
	await _fly(1.0, Vector3.RIGHT)
	paused = true
	await process_frame
	var at := wings[0].position
	var hits := mob.hits
	for i in 180:
		await physics_frame
	_check(wings[0].position == at and mob.hits == hits, "pause")
	paused = false
	await _fly(1.2)
	_check(mob.hits > hits, "resumes")
	_clear()


func _leave() -> void:
	_stage(2)
	var mob := _target(Vector3(4,0,0))
	await _fly(1.0)
	var gone: Node3D = wings.pop_back()
	var stays := wings[0]
	gone.retire()
	gone.retire()
	stays.set_physics_process(false)
	var hits := mob.hits
	await _fly(.2)
	_check(is_instance_valid(gone) and not gone.is_in_group(&"wings"), "short exit")
	await _fly(1.5)
	_check(not is_instance_valid(gone) and mob.hits == hits, "retired and freed")
	stays.set_physics_process(true)
	pilot.free()
	await _fly(.1)
	var at := stays.position
	await _fly(1.5)
	_check(stays.position == at and mob.hits == hits, "stops without a pilot")
	stays.retire()
	await _fly(.5)
	_check(not is_instance_valid(stays), "retires without a pilot")
	wings.clear()
