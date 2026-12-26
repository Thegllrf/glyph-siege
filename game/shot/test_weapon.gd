extends SceneTree
## godot --headless --path game --script res://shot/test_weapon.gd

class Target extends Node3D:
	var hits := 0
	var total := 0
	var remove_on_hit: Node3D

	func take_hit(amount: int) -> void:
		hits += 1
		total += amount
		if remove_on_hit:
			remove_on_hit.remove_from_group(&"mobs")


var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(result: bool, label: String) -> void:
	if not result:
		failures += 1
		push_error(label)


func _target(x: float, z: float) -> Target:
	var mob := Target.new()
	mob.position = Vector3(x, 0, z)
	root.add_child(mob)
	mob.add_to_group(&"mobs")
	return mob


## 象: a ring around the mech without a limit on the number of enemies.
func _stamps(weapon: Node3D) -> void:
	weapon.configure("象")
	_check(is_equal_approx(weapon.reach(), 3.2), "reach of the stamp")
	var ring: Array[Target] = []
	for i in 30:
		var turn := i * TAU / 30.0
		ring.append(_target(3.1 * cos(turn), 3.1 * sin(turn)))
	var beyond := _target(3.3, 0)
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(ring.all(func(m: Target) -> bool: return m.hits == 1) and beyond.hits == 0, "a stamp hits everyone in the ring")
	await create_timer(0.3).timeout
	_check(absf(ring[0].position.x - 3.7) < 0.05 and is_equal_approx(beyond.position.x, 3.3), "a stamp pushes a little")
	for mob: Target in ring:
		mob.position = mob.position.normalized() * 3.1
	weapon.upgrade()
	for i in 2:
		weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(ring[0].hits == 3 and beyond.hits == 2, "larger ring")
	await create_timer(0.3).timeout
	for mob: Target in ring:
		mob.position = mob.position.normalized() * 3.1
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	await create_timer(0.3).timeout
	_check(absf(ring[0].position.length() - 4.6) < 0.05 and absf(ring[7].position.length() - 4.6) < 0.05, "thrown back 1.5 m")
	weapon.blast = 0.5
	weapon.pierce = 2
	_check(is_equal_approx(weapon.reach(), 4.2 * 1.6), "items widen the ring")
	weapon.blast = 0.0
	weapon.pierce = 0
	for mob in get_nodes_in_group(&"mobs"):
		mob.remove_from_group(&"mobs")
	weapon.configure("炮")
	_check(weapon.reach() == 16.0, "reach of the others")


func _test() -> void:
	var weapon := preload("res://shot/weapon.tscn").instantiate()
	root.add_child(weapon)
	var far := _target(16, 0)
	var middle := _target(2, 0)
	var fourth := _target(13, 0)
	var near := _target(1, 0.5)
	var behind := _target(-1, 0)
	var wide := _target(0.5, 0.56)
	var beyond := _target(16.01, 0)
	var dead := _target(0.25, 0)
	dead.queue_free()
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(near.hits == 1 and middle.hits + fourth.hits + far.hits == 0, "nearest only")
	weapon.upgrade()
	weapon.damage = 2
	weapon.shoot(Vector3.ZERO, Vector3(5, 22, 0))
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(near.hits == 3 and near.total == 5 and middle.hits == 0, "upgrade reset")
	weapon.upgrade()
	weapon.shoot(Vector3.ZERO, Vector3.UP)
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check([near.hits, middle.hits, fourth.hits, far.hits] == [4, 1, 1, 0], "third shot and idempotent upgrade")
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	near.remove_on_hit = middle
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check([near.hits, middle.hits, fourth.hits, far.hits] == [7, 1, 2, 1], "sixth shot skips removed mob")
	_check(behind.hits + wide.hits + beyond.hits + dead.hits == 0, "rejected targets")
	weapon.shoot(Vector3(1, 0, 0.5), Vector3.RIGHT)
	_check(near.hits == 8, "overlapping target")
	for mob in get_nodes_in_group(&"mobs"):
		mob.remove_from_group(&"mobs")

	var discharge: Array[bool] = []
	var impacts: Array[bool] = []
	weapon.discharged.connect(func(piercing: bool): discharge.append(piercing))
	weapon.impact.connect(func(_point: Vector3, piercing: bool): impacts.append(piercing))
	weapon.configure("車")
	var laser_targets := [_target(1, 0), _target(2, 0.58), _target(3, 0), _target(4, 0), _target(5, 0)]
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(laser_targets.map(func(m): return m.hits) == [1, 0, 1, 0, 0], "laser pierces two")
	weapon.upgrade()
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(laser_targets.map(func(m): return m.hits) == [2, 1, 2, 1, 0], "wide laser pierces four")
	_check(impacts.count(true) == 6 and discharge == [true, true], "laser signals")
	for mob in laser_targets:
		mob.remove_from_group(&"mobs")

	weapon.configure("炮")
	var direct := _target(6, 0)
	var group := [_target(6, 1), _target(6, 1.5), _target(6, -2), _target(6, 2.1),
		_target(6, 2.2), _target(6, 2.9), _target(6, 3.15), _target(6, 3.22), _target(6, 3.26)]
	group[1].position.y = 8.0
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(group.map(func(m): return m.hits) == [1, 1, 1, 1, 0, 0, 0, 0, 0], "splash four by XZ")
	weapon.upgrade()
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(group.map(func(m): return m.hits) == [2, 2, 2, 2, 1, 1, 1, 0, 0], "splash seven")
	_check(direct.hits == 2 and direct.total == 4 and group[4].total == 2, "one hit per mob and damage preserved")
	_check(impacts.count(false) == 13 and discharge.count(false) == 2, "cannon signals")
	for mob in group:
		mob.remove_from_group(&"mobs")
	var edge := _target(6, 3.25)
	var outside := _target(6, 3.26)
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(edge.hits == 1 and outside.hits == 0, "large blast edge")
	weapon.configure("炮")
	edge.position.z = 2.25
	outside.position.z = 2.26
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(edge.hits == 2 and outside.hits == 0, "normal blast edge")
	direct.remove_from_group(&"mobs")
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(edge.hits == 2 and outside.hits == 0, "miss does not explode")
	var close := _target(2.7, 0)
	var beside := _target(2.7, 1)
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(close.hits == 1 and beside.hits == 0, "point-blank hit does not explode")
	close.position.x = 2.75
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	_check(close.hits == 2 and beside.hits == 1, "blast at minimum distance")
	for mob in get_nodes_in_group(&"mobs"):
		mob.remove_from_group(&"mobs")
	await _stamps(weapon)
	var row := [_target(4, 0), _target(5, 0), _target(6, 0)]
	for glyph in ["馬", "弓", "光", "火"]:
		weapon.configure(glyph)
		weapon.upgrade()
		discharge.clear()
		impacts.clear()
		for i in 3:
			weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
		if glyph == "光":
			_check(impacts.count(true) == 9 and discharge.count(true) == 3, "legacy laser")
		elif glyph == "火":
			_check(impacts.count(false) == 9 and discharge.count(false) == 3, "legacy cannon")
		else:
			_check(discharge == [false, false, true] and impacts.size() == 5, glyph + " third shot")
	var expected := [12, 8, 8]
	_check(row.map(func(m): return m.hits) == expected, "one hit per target per volley")
	weapon.configure("馬")
	weapon.crowd = true
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	expected = [expected[0] + 1, expected[1] + 1, expected[2]]
	_check(row.map(func(m): return m.hits) == expected, "馬 hits two in a crowd")
	var volleys: int = weapon.get_child_count()
	paused = true
	await create_timer(0.40).timeout # Longer than the longest effect, while paused.
	_check(volleys > 0 and weapon.get_child_count() == volleys, "pause keeps volleys")
	paused = false
	await create_timer(0.40).timeout
	await process_frame
	_check(weapon.get_child_count() == 0, "volley effects freed")
	_check(row.map(func(m): return m.hits) == expected, "visual projectiles cannot damage twice")
	print("Weapon checks complete. Failures: ", failures)
	quit(1 if failures else 0)
