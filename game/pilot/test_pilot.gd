extends SceneTree
## godot --headless --path game --script res://pilot/test_pilot.gd

var shots: Array[Vector3] = []
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(result: bool, label: String) -> void:
	if not result:
		failures += 1
		push_error(label)


func _test() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	var pilot := preload("res://pilot/pilot.tscn").instantiate()
	root.add_child(pilot)
	pilot.set_physics_process(false)
	pilot.fire.connect(func(_origin: Vector3, dir: Vector3): shots.append(dir))
	pilot._move(Vector2(1, -1), 1.0)
	_check(is_equal_approx(pilot.position.length(), pilot.move_speed), "diagonal normalized")
	pilot._move(Vector2(-1, 1), 20.0)
	_check(pilot.position == Vector3(-14, 0, 14), "arena bounds")
	pilot.position = Vector3.ZERO
	Input.action_press("move_up")
	pilot._physics_process(0.1)
	Input.action_release("move_up")
	_check(pilot.position.z < 0.0 and shots.is_empty(), "forward and no empty shots")
	pilot.position = Vector3.ZERO
	for xz in [Vector3(0, 0, -7), Vector3(3, 15, 0)]:
		var target := Node3D.new()
		target.position = xz
		root.add_child(target)
		target.add_to_group("mobs")
	pilot._target_and_fire(0.01)
	_check(shots == [Vector3.RIGHT], "nearest in XZ")
	get_nodes_in_group("mobs").back().queue_free()
	pilot._target_and_fire(0.15)
	_check(shots.size() == 1, "cooldown")
	pilot._target_and_fire(0.22)
	_check(shots == [Vector3.RIGHT, Vector3.FORWARD], "retarget before deferred deletion")
	get_nodes_in_group("mobs").front().position.z = -18.0
	pilot._target_and_fire(1.0)
	_check(shots.size() == 2, "out of range")
	pilot.set_evolved()
	_check(root.get_camera_3d() == pilot.get_node("Camera"), "active camera")
	pilot.free()
	_check_through()
	print("Pilot checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## The strokes of every mech shine through what covers them, but not through its own parts. Enemies stay as they are.
func _check_through() -> void:
	var arena := preload("res://core/arena.gd").new()
	root.add_child(arena)
	var pilot := Node3D.new()
	pilot.name = "Pilot"
	arena.add_child(pilot)
	for glyph in ["車", "馬", "炮", "象"]:
		var mech := preload("res://glyph/factory.gd").make(glyph)
		pilot.add_child(mech)
		var strokes := 0
		for part: MeshInstance3D in mech.find_children("*", "MeshInstance3D", true, false):
			var stroke := part.name.begins_with("Stroke")
			strokes += int(stroke)
			_check((part.material_overlay != null) == stroke, "%s: only strokes shine through, not %s" % [glyph, part.name])
			for i in part.mesh.get_surface_count():
				var skin := part.get_active_material(i) as BaseMaterial3D
				_check(skin == null or skin.transparency or skin.stencil_flags == BaseMaterial3D.STENCIL_FLAG_WRITE, "%s shines through its own %s" % [glyph, part.name])
				_check(skin == null or skin.transparency or skin.stencil_reference == (1 if stroke else 2), "Shots do not know what the character of %s is: %s" % [glyph, part.name])
		_check(strokes == {"車": 7, "馬": 10, "炮": 9, "象": 12}[glyph], "%s has %d strokes" % [glyph, strokes])
		mech.free()
	arena.free()
