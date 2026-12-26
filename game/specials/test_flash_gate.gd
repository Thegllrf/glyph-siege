extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://specials/test_flash_gate.gd

const FlashGate := preload("res://specials/flash_gate.gd")

var player := Node3D.new()
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	call_deferred("_test")


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _spawn_gate(edge_pos := Vector3.INF, open_seconds := 6.5) -> FlashGate:
	events.clear()
	var gate := FlashGate.new()
	root.add_child(gate)
	gate.triggered.connect(func(g: String): events.append("triggered:" + g))
	gate.expired.connect(func(): events.append("expired"))
	gate.cue.connect(func(id: String): events.append("cue:" + id))
	gate.deploy(player, edge_pos, open_seconds)
	gate.set_physics_process(false)
	return gate


func _tick(gate: FlashGate, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		gate._physics_process(1.0 / 60.0)


func _test() -> void:
	root.add_child(player)
	player.global_position = Vector3(2.0, 0.0, 1.0)

	# 1. Auto edge placement stays near arena edge within ±12.5
	var auto_gate := _spawn_gate()
	var ap := auto_gate.global_position
	_check(auto_gate.active and not auto_gate.triggered_once, "auto gate active")
	_check(is_equal_approx(auto_gate.remaining, 6.5) and is_equal_approx(auto_gate.duration, 6.5), "default duration 6.5s")
	_check(absf(ap.x) <= 12.5 and absf(ap.z) <= 12.5 and is_zero_approx(ap.y), "auto gate within ±12.5")
	_check(maxf(absf(ap.x), absf(ap.z)) >= 10.0, "auto gate near arena edge")
	var gate_chassis := auto_gate._gate_rig.get_node_or_null("Chassis") as Node3D
	var gate_armor := gate_chassis.get_node_or_null("Armor") as MeshInstance3D if gate_chassis else null
	_check(gate_chassis != null and is_equal_approx(gate_chassis.rotation.x, deg_to_rad(-27.0)), "门 tilted -27 deg")
	_check(auto_gate._gate_rig.get_node_or_null("Skirt") != null, "门 has ground skirt shadow")
	_check(gate_armor != null and gate_armor.mesh is ArrayMesh and gate_armor.mesh.get_surface_count() >= 1 and gate_armor.mesh.get_aabb().size.length() > 0.5, "门 batched ArrayMesh valid")
	var flash_mesh := FlashGate._get_glyph_mesh("闪")
	_check(flash_mesh is ArrayMesh and flash_mesh.get_surface_count() >= 1 and flash_mesh.get_aabb().size.length() > 0.5, "闪 batched ArrayMesh valid")
	auto_gate.retire()
	auto_gate.queue_free()

	# 2. Explicit edge_pos clamps within ±12.5
	var clamped := _spawn_gate(Vector3(18.0, 5.0, -16.0), 4.0)
	_check(clamped.global_position == Vector3(12.5, 0.0, -12.5), "explicit edge_pos clamped to ±12.5")
	clamped.retire()
	clamped.queue_free()

	# 3. Pause freezes gate countdown and trigger; crossing emits triggered("闪") once + spawns self-freeing afterimages
	player.global_position = Vector3(8.0, 0.0, 0.0)
	var gate := _spawn_gate(Vector3(11.0, 0.0, 0.0), 3.0)
	paused = true
	player.global_position = Vector3(11.0, 0.0, 0.0)
	_tick(gate, 1.5)
	_check(gate.active and not gate.triggered_once and is_equal_approx(gate.remaining, 3.0) and events.is_empty(), "pause freezes FlashGate")
	paused = false

	# Move outside first and let countdown tick
	player.global_position = Vector3(7.5, 0.0, 0.0)
	_tick(gate, 0.5)
	_check(gate.active and gate.remaining < 2.6 and events.is_empty(), "open countdown ticks down without trigger")

	# Pass through gate opening (within 1.35 radius)
	player.global_position = Vector3(11.6, 0.0, 0.4)
	_tick(gate, 0.05)
	_check(gate.triggered_once and not gate.active, "crossing triggers gate once")
	_check(events == ["triggered:闪", "cue:evolve"], "emits triggered(闪) and cue(evolve)")
	_check(gate.afterimage_count() >= 1, "initial afterimage spawned")

	# Move player across the arena over ~2.0s to spawn trail afterimages
	var peak_afterimages := gate.afterimage_count()
	for step in 10:
		player.global_position += Vector3(-0.7, 0.0, 0.2)
		_tick(gate, 0.2)
		var count := gate.afterimage_count()
		peak_afterimages = maxi(peak_afterimages, count)
		_check(count <= FlashGate.MAX_AFTERIMAGES, "afterimage count capped")
	_check(peak_afterimages >= 2, "moving player leaves multiple afterimages")
	_check(events.count("triggered:闪") == 1 and events.count("expired") == 0, "triggered only once and never expired")

	# Continue ticking past trail + fade lifetime: all afterimages self-free
	_tick(gate, 1.5)
	_check(gate.afterimage_count() == 0 and gate.get_child_count() == 0, "all afterimages self-fade and free")
	_check(events.count("expired") == 0, "no expired after trigger")

	# 4. Timeout without crossing emits expired once
	player.global_position = Vector3.ZERO
	var timed := _spawn_gate(Vector3(-11.5, 0.0, 0.0), 2.0)
	_tick(timed, 1.5)
	_check(timed.active and events.is_empty(), "still active before timeout")
	_tick(timed, 0.8)
	_check(not timed.active and not timed.triggered_once and is_zero_approx(timed.remaining), "expired cleanly on timeout")
	_check(events == ["expired"] and timed.get_child_count() == 0, "emits expired once and clears visuals")
	_tick(timed, 1.0)
	_check(events.count("expired") == 1, "expired never repeats")

	# 5. retire() mid-trail immediately stops spawning and clears all nodes with 0 leaks
	player.global_position = Vector3(11.0, 0.0, 2.0)
	var aborted := _spawn_gate(Vector3(11.0, 0.0, 2.0), 5.0)
	_tick(aborted, 0.05)
	for step in 3:
		player.global_position += Vector3(-0.8, 0.0, 0.0)
		_tick(aborted, 0.2)
	_check(aborted.afterimage_count() >= 2, "active afterimages present before retire")
	aborted.retire()
	_check(not aborted.active and aborted.afterimage_count() == 0 and aborted.get_child_count() == 0, "retire clears gate and all afterimages")
	for step in 4:
		player.global_position += Vector3(-0.8, 0.0, 0.0)
		_tick(aborted, 0.2)
	_check(aborted.afterimage_count() == 0 and aborted.get_child_count() == 0, "retired gate spawns no further afterimages")
	aborted.queue_free()

	await process_frame
	print("FlashGate checks complete. Failures: ", failures)
	quit(1 if failures else 0)
