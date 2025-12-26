extends SceneTree
## godot --headless --path game --script res://stock/test_drops.gd

const Drops := preload("res://stock/drops.gd")
var fails := 0
var items: Array[Vector2i] = []
var field := Drops.new()
var pilot := Node3D.new()


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		fails += 1


func _advance(ticks: int) -> void:
	for i in ticks:
		field._physics_process(1.0 / 60.0)


func _test() -> void:
	var arena := Node3D.new()
	arena.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(arena)
	arena.add_child(field)
	arena.add_child(pilot)
	field.setup(pilot)
	field.collected.connect(func(index: int, amount: int): items.append(Vector2i(index, amount)))
	field.drop(Vector3.ZERO, -1, 1)
	field.drop(Vector3.ZERO, field.GLYPHS.size(), 1)
	field.drop(Vector3.ZERO, 1, 0)
	_check(field.get_child_count() == 0, "Invalid element accepted")
	field.drop(Vector3(4, 0, 0), 3, 7)
	var token := field.get_child(0) as MeshInstance3D
	_check(token.mesh.get_surface_count() == 3, "Expected shared metal, brass and light surfaces")
	_check(token.mesh.get_aabb().size.z > 0.2, "Seal should be three-dimensional")
	_advance(20)
	var pose := token.global_transform
	_check(token.get_node("Wake").visible, "Missing trail on magnetic pull")
	paused = true
	for i in 4:
		await physics_frame
	_advance(450)
	_check(items.is_empty() and token.global_transform == pose, "Paused flight advanced")
	paused = false
	pilot.position.x = -9
	_advance(40)
	_check(items == [Vector2i(3, 7)], "Pickup failed to follow moving pilot")
	_advance(480)
	_check(items.size() == 1, "Emitted a reward twice")
	await process_frame
	await process_frame
	_check(field.get_child_count() == 0, "Collected visuals lingered")

	field.set_physics_process(false)
	items.clear()
	pilot.position = Vector3.ZERO
	for i in 5:
		field.drop(Vector3(4.2 + i, 0, 0), i, 2 + i)
	_advance(359)
	_check(items.is_empty(), "Premature collection beyond four metres")
	paused = true
	var hover := (field.get_child(0) as Node3D).global_transform
	_advance(500)
	_check(items.is_empty() and (field.get_child(0) as Node3D).global_transform == hover,
		"Paused hover advanced")
	paused = false
	_advance(64)
	items.sort()
	_check(items == [Vector2i(0, 2), Vector2i(1, 3), Vector2i(2, 4), Vector2i(3, 5), Vector2i(4, 6)],
		"Missing or duplicated auto-collect payloads")
	await process_frame
	items.clear()
	for i in 80:
		field.drop(Vector3(10, 0, 7), i % 5, 1)
	_check(field.get_child(0).mesh == field.get_child(5).mesh, "Geometry cache not reused")
	field.clear()
	_advance(500)
	await process_frame
	_check(items.is_empty() and field.get_child_count() == 0, "Reset gave rewards or leaked a node")

	# The inventory can reset the arena synchronously in response to a pickup.
	for i in 3:
		field.drop(Vector3.ZERO, 0, 2)
	field.collected.connect(_replace_pending, CONNECT_ONE_SHOT)
	_advance(55)
	await process_frame
	_check(items == [Vector2i(0, 2)] and field.get_child_count() == 1,
		"Signal callback touched stale entries or lost the next drop")
	_advance(450)
	_check(items == [Vector2i(0, 2), Vector2i(4, 8)], "Fresh drop lost after reset")
	items.clear()

	field.drop(Vector3.ZERO, 1, 5)
	pilot.queue_free()
	_advance(80)
	await process_frame
	_check(items.is_empty() and field.get_child_count() == 0, "Orphaned token after pilot removal")
	arena.free()
	print("Element drop test failures: ", fails)
	quit(1 if fails else 0)


func _replace_pending(_index: int, _amount: int) -> void:
	field.clear()
	field.drop(Vector3(14, 0, 14), 4, 8)
