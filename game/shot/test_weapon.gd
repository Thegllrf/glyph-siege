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
	await create_timer(0.40).timeout
	_check(weapon.get_child_count() == 0, "tracers and sparks freed")
	print("Weapon checks complete. Failures: ", failures)
	quit(1 if failures else 0)
