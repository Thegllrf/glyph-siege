extends SceneTree
## godot --headless --fixed-fps 60 --path game -s res://aim/test_aim.gd
const Aim := preload("res://aim/aim.gd")

var failures := 0
var shots: Array[Vector3] = []


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _test() -> void:
	_reading()
	Aim.manual = false
	Aim.rest()
	print("Aim checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## What the pilot does with the direction and the trigger.
func _reading() -> void:
	Aim.hand = Vector2(3, 4)
	Aim.trigger = true
	Aim.far = 5.0
	var pilot := preload("res://pilot/pilot.tscn").instantiate()
	root.add_child(pilot)
	pilot.set_physics_process(false)
	pilot.fire.connect(func(_from: Vector3, way: Vector3) -> void: shots.append(way))
	check(not Aim.trigger and Aim.hand == Vector2.ZERO and Aim.far == 0.0, "a new game begins at rest")
	check(not Aim.manual, "automatic is the default")
	Aim.hand = Vector2.RIGHT
	Aim.trigger = true
	pilot._target_and_fire(1.0)
	check(shots.is_empty(), "automatic aiming does not look at the hand")
	var foe := Node3D.new()
	foe.position = Vector3(0, 0, -5)
	root.add_child(foe)
	foe.add_to_group(&"mobs")
	pilot._target_and_fire(1.0)
	check(shots == [Vector3.FORWARD], "it takes the nearest")
	Aim.manual = true
	Aim.trigger = false
	pilot._target_and_fire(1.0)
	check(shots.size() == 1 and pilot._aim.visible, "no shot without the trigger, but the direction shows")
	Aim.trigger = true
	pilot._target_and_fire(0.01)
	check(shots.size() == 2 and shots[-1].is_equal_approx(Vector3.RIGHT), "at once, and where the hand points")
	Aim.hand = Vector2(0, 0.2)
	pilot._target_and_fire(0.1)
	check(shots.size() == 2, "the rate of fire holds")
	pilot._target_and_fire(0.27)
	check(shots.size() == 3 and shots[-1].is_equal_approx(Vector3.BACK), "the length of the hand does not count")
	Aim.hand = Vector2.ZERO
	pilot._target_and_fire(0.37)
	check(shots.size() == 4 and shots[-1].is_equal_approx(Vector3.BACK), "without a direction the last one stays")
	Aim.trigger = false
	for i in 5:
		pilot._target_and_fire(0.5)
	Aim.trigger = true
	pilot._target_and_fire(0.01)
	pilot._target_and_fire(0.01)
	check(shots.size() == 5, "a pause saves no shots up")
	pilot.free()
	foe.free()
