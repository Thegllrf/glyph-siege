extends SceneTree
## godot --headless --path game --script res://specials/test_rare.gd

const Rare := preload("res://specials/rare.gd")
const Rig := preload("res://specials/rare_rig.gd")
var player := Node3D.new()
var events: Array[String] = []
var failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)

func _unit(text: String, pos := Vector3(4, 0, 0)) -> Rare:
	events.clear()
	var unit := Rare.new()
	root.add_child(unit)
	unit.global_position = pos
	unit.contact.connect(func(): events.append("contact"))
	unit.destroyed.connect(func(): events.append("destroyed"))
	unit.escaped.connect(func(): events.append("escaped"))
	unit.changed.connect(func(symbol): events.append(symbol))
	unit.cue.connect(func(id): events.append(id))
	unit.deploy(text, player)
	unit.set_physics_process(false)
	_check(unit.glyph == text and unit.alive and unit.is_in_group("mobs"), "spawn %s" % text)
	_check(unit.current_hp == unit.max_hp and unit.max_hp > 0, "hp initialized")
	return unit

func _tick(unit: Rare, seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		unit._physics_process(1.0 / 60.0)
		var p := unit.global_position
		_check(absf(p.x) <= 14.0 and absf(p.z) <= 14.0 and is_zero_approx(p.y), "inside arena")

func _test() -> void:
	root.add_child(player)
	var granny := _unit("奶奶", Vector3(-13.5, 0, 8))
	granny.take_hit(999)
	_check(granny.alive and granny.guarded, "granny visible first")
	_tick(granny, 0.8)
	granny.take_hit(999)
	granny.take_hit(999)
	_check(events == ["destroyed"] and not granny.is_in_group("mobs"), "one reward")
	var runner := _unit("奶奶", Vector3(13.5, 0, -8))
	_tick(runner, 15)
	runner.take_hit(999)
	_check(events == ["escaped"], "safe getaway")

	var xi := _unit("熙")
	_check(not xi.guarded, "shell takes hits immediately")
	xi.take_hit(999)
	_tick(xi, 2.5)
	_check(xi.glyph == "熙" and xi.current_hp == 1 and xi.guarded and events.is_empty(), "protected charge")
	_tick(xi, 0.5)
	_check(events == ["spark"] and not xi.guarded, "harmless spark")
	var shell_point := xi.global_position
	xi.take_hit(999)
	xi.take_hit(999)
	_check(events == ["spark", "boom", "区"] and xi.glyph == "区" and xi.guarded, "shell break only")
	_check(xi.global_position == shell_point and xi.is_in_group("mobs") and xi.current_hp == xi.max_hp, "intact inner form")
	_tick(xi, 1.7)
	_check(xi.global_position.distance_to(shell_point) > 2.0, "frame turn")
	xi.take_hit(999)
	_check(events.back() == "destroyed" and events.count("destroyed") == 1, "frame kill")

	var rain := _unit("雨")
	_check(rain._rings.size() == 4, "four warnings")
	paused = true
	_tick(rain, 2.7)
	_check(events == ["rain"], "pause suppresses damage")
	paused = false
	for i in 3:
		rain.take_hit(1)
		_check(rain.current_hp == 3 - i, "indicator count")
	rain.take_hit(1)
	_tick(rain, 2.5)
	_check(events.count("contact") == 1, "water hits at marked position")
	_tick(rain, 1.5)
	_check(rain._rings.size() == 4 and events.count("rain") == 2, "repeat volley")
	rain.take_hit(1)
	_check(rain.glyph == "鸡" and rain._rings.is_empty() and events.back() == "鸡", "rain canceled")
	rain.take_hit(999)
	_tick(rain, 0.6)
	_check(rain.alive and events.count("contact") == 1 and events.count("jump") == 1, "first jump telegraph")
	_tick(rain, 1.4)
	_check(events.count("jump") == 2 and events.count("contact") == 3, "exactly two landings")
	rain.take_hit(999)
	_check(events.count("destroyed") == 1, "chicken counted once")

	var chick: Node3D = Rig.new("鸡")
	root.add_child(chick)
	_check(not chick._part("Fluff").visible and chick._part("Strap").visible, "spare fluff is not shown on the chick")
	chick.leave(true)
	_check(chick._flakes.size() == 9, "a puff of fluff when it is beaten")
	for i in 72:
		if not chick.is_queued_for_deletion():
			chick._process(1.0 / 60.0)
	_check(chick.is_queued_for_deletion(), "the beaten chick is gone after a second")

	var singer := _unit("雨")
	_tick(singer, 2.4)
	var body: Node3D = singer._model
	for lamps in [4, 3, 2, 1]:
		_check(singer.current_hp == lamps, "one hit, one lamp")
		for i in 24:
			body._process(1.0 / 60.0)
		var faces := body.find_children("Face*", "MeshInstance3D", true, false).filter(func(face: Node3D) -> bool: return face.visible)
		_check(faces.size() == 1 and faces[0].name == "Face%d" % lamps, "make-up of stage %d" % lamps)
		_check(body._part("Torn").visible == (lamps == 1) and body._part("Umbrella").visible == (lamps > 1), "umbrella of stage %d" % lamps)
		if lamps > 1:
			singer.take_hit(1)
	singer.retire()
	singer.queue_free()

	var pending := _unit("雨")
	pending.retire()
	_tick(pending, 15)
	_check(events == ["rain"] and not pending.is_in_group("mobs") and pending.get_child_count() == 0, "cancelled all")
	pending.queue_free()
	var timeout := _unit("熙", Vector3(-14, 0, -14))
	_tick(timeout, 14.1)
	_check(events == ["spark", "escaped"], "elite timeout")
	await process_frame
	_check(get_nodes_in_group("mobs").is_empty(), "no stale mobs")
	print("Rare checks complete. Failures: ", failures)
	quit(1 if failures else 0)
