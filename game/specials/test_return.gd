extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://specials/test_return.gd

const ReturnUnit := preload("res://specials/return_unit.gd")

var player := Node3D.new()
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _spawn(pos: Vector3, arrival_dir := Vector3.ZERO) -> ReturnUnit:
	events.clear()
	var unit := ReturnUnit.new()
	root.add_child(unit)
	unit.global_position = pos
	unit.destroyed.connect(func(): events.append("destroyed"))
	unit.escaped.connect(func(): events.append("escaped"))
	unit.contact.connect(func(): events.append("contact"))
	unit.changed.connect(func(g: String): events.append("changed:" + g))
	unit.award.connect(func(title: String): events.append("award:" + title))
	unit.cue.connect(func(id: String): events.append("cue:" + id))
	unit.deploy(player, arrival_dir)
	unit.set_physics_process(false)
	_check(unit.alive and unit.glyph == "回" and unit.is_in_group(&"mobs"), "spawn 回 in mobs")
	_check(unit.current_hp == 3 and unit.max_hp == 3 and not unit.guarded, "回 initial hp and unguarded")
	_check(unit.award_title == "有来有回", "award title matches spec")
	var chassis := unit._model.get_node_or_null("Chassis") as Node3D
	var armor := chassis.get_node_or_null("Armor") as MeshInstance3D if chassis else null
	_check(chassis != null and is_equal_approx(chassis.rotation.x, deg_to_rad(-27.0)), "回 tilted -27 deg")
	_check(unit._model.get_node_or_null("Skirt") != null, "回 has ground skirt shadow")
	_check(armor != null and armor.mesh is ArrayMesh and armor.mesh.get_surface_count() >= 1 and armor.mesh.get_aabb().size.length() > 0.5, "回 batched ArrayMesh valid")
	return unit


func _tick(unit: ReturnUnit, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		unit._physics_process(1.0 / 60.0)
		var p := unit.global_position
		_check(absf(p.x) <= 14.0 and absf(p.z) <= 14.0 and is_zero_approx(p.y), "inside arena bounds")


func _test() -> void:
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.0, 6.0)

	# 1. Default arrival_dir auto-aims toward target
	var aimed := _spawn(Vector3(-8.0, 0.0, 6.0), Vector3.ZERO)
	_tick(aimed, 0.4)
	_check(aimed.global_position.x > -7.2, "zero arrival_dir advances toward target")
	aimed.retire()
	aimed.queue_free()

	# 2. Inbound approach, pause freeze, shell break + guard protection, reversal, catch award
	var dir := Vector3(1.0, 0.0, 0.0)
	var unit := _spawn(Vector3(-10.0, 0.0, 0.0), dir)
	_tick(unit, 0.8)
	var mid_pos := unit.global_position
	_check(mid_pos.x > -8.2 and is_equal_approx(mid_pos.z, 0.0), "回 advances along arrival_dir")

	paused = true
	_tick(unit, 1.0)
	_check(unit.global_position == mid_pos and events.is_empty(), "pause freezes ReturnUnit")
	paused = false

	# Same-frame massive double hit must NOT wipe both phases
	unit.take_hit(999)
	unit.take_hit(999)
	_check(unit.alive and unit.glyph == "口" and unit.is_in_group(&"mobs"), "shell break keeps 1 mob slot")
	_check(unit.current_hp == 2 and unit.max_hp == 2 and unit.guarded, "inner 口 intact and guarded")
	_check(unit.global_position == mid_pos, "shell break keeps exact XZ position")
	_check(is_equal_approx(unit._base_scale.x, ReturnUnit.INNER_SCALE), "inner 口 scaled down ~0.72")
	_check(events.has("changed:口") and events.has("cue:shell"), "emits changed(口) and cue(shell)")
	_check(not events.has("destroyed") and not events.has("award:有来有回"), "no premature kill/award")

	# Immediate follow-up hit during 0.55s guard is blocked
	_tick(unit, 0.25)
	unit.take_hit(999)
	_check(unit.alive and unit.guarded and unit.current_hp == 2, "guard blocks follow-up within 0.55s")

	# After 0.55s guard expires and 口 sprints back along -arrival_dir
	_tick(unit, 0.40)
	_check(not unit.guarded, "guard expires after 0.55s")
	var retreat_delta := unit.global_position - mid_pos
	_check(retreat_delta.dot(-dir) > 2.0, "inner 口 reverses along -arrival_dir")

	# Catch and defeat retreating 口
	unit.take_hit(1)
	_check(unit.alive and unit.current_hp == 1, "inner 口 takes 2 HP to defeat")
	unit.take_hit(1)
	unit.take_hit(999)
	_check(not unit.alive and not unit.is_in_group(&"mobs"), "defeated 口 leaves mobs")
	_check(events.count("award:有来有回") == 1 and events.count("destroyed") == 1, "emits award and destroyed once")
	_check(events.count("escaped") == 0, "caught unit does not emit escaped")

	# 3. Retreat escape emits escaped with 0 destroyed / 0 award
	var runner := _spawn(Vector3(-10.0, 0.0, -4.0), Vector3(1.0, 0.0, 0.0))
	_tick(runner, 0.5)
	runner.take_hit(3)
	_check(runner.glyph == "口" and runner.alive, "runner shell broken")
	_tick(runner, 3.0)
	_check(not runner.alive and not runner.is_in_group(&"mobs"), "escaped runner retired")
	_check(events.count("escaped") == 1, "escaped emitted once")
	_check(events.count("destroyed") == 0 and events.count("award:有来有回") == 0, "no destroyed or award on escape")

	# 4. Inbound contact emits contact with cooldown
	player.global_position = Vector3.ZERO
	var rammer := _spawn(Vector3(0.4, 0.0, 0.0), Vector3(-1.0, 0.0, 0.0))
	_tick(rammer, 0.2)
	_check(events.count("contact") == 1, "contact emitted once during cooldown")
	rammer.retire()
	rammer.queue_free()

	# 5. retire() cleans all child visuals/effects with 0 leaks
	var cleanup := _spawn(Vector3(-6.0, 0.0, 2.0), Vector3(1.0, 0.0, 0.0))
	cleanup.take_hit(3)
	_check(cleanup.get_child_count() > 1, "burst and rig children exist before retire")
	cleanup.retire()
	_tick(cleanup, 3.0)
	_check(not cleanup.alive and not cleanup.is_in_group(&"mobs") and cleanup.get_child_count() == 0, "retire clears all children")
	cleanup.queue_free()

	await process_frame
	_check(get_nodes_in_group(&"mobs").is_empty(), "no stale mobs remain")
	print("ReturnUnit checks complete. Failures: ", failures)
	quit(1 if failures else 0)
