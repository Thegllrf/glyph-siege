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

# The volume of the strokes and of all the rest, and the number of triangles.
func _bones(body: Node3D) -> Vector3:
	var sum := Vector3.ZERO
	for part: MeshInstance3D in body._parts.values():
		var data := part.mesh.surface_get_arrays(0)
		var corners: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var kinds: PackedVector2Array = data[Mesh.ARRAY_TEX_UV2]
		var order: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		var volumes := Vector2.ZERO
		for i in range(0, order.size(), 3):
			volumes[int(kinds[order[i]].y >= 9.5)] += corners[order[i]].dot(corners[order[i + 1]].cross(corners[order[i + 2]])) / 6.0
		sum += Vector3(absf(volumes.x), absf(volumes.y), order.size() / 3.0)
	return sum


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
		for i in 60:
			body._process(1.0 / 60.0)
		_check(absf(body.ruin - (4 - lamps)) < 0.1, "make-up of stage %d" % lamps)
		_check(body._part("Face").visible == (lamps > 1), "her face of stage %d" % lamps)
		for id: String in ["Fury", "Jaw", "Fangs"]:
			_check(body._part(id).visible == (lamps == 1), "the broken mask of stage %d" % lamps)
		_check((body._part("BrimR").rotation.z < -0.4) == (lamps == 1), "the hat of stage %d" % lamps)
		for i in 4:
			var heat: float = body._part("Dot%d" % i).material_override.get_shader_parameter("heat")
			_check((heat > 0.9) == (i < lamps), "drop %d of stage %d" % [i, lamps])
		if lamps > 1:
			singer.take_hit(1)
	singer.retire()
	singer.queue_free()

	# 字骨: what stands on the board are the strokes themselves. docs/BONE.md
	for text: String in {"雨": 0, "熙": 0, "奶奶": 0, "区": 0}:
		var own: Node3D = Rig.new(text)
		root.add_child(own)
		own._process(0.0)
		var low := INF
		var share := _bones(own)
		for part: MeshInstance3D in own._parts.values():
			if part.visible and part.is_visible_in_tree():
				for corner in own.global_transform.affine_inverse() * part.global_transform * part.mesh.get_faces():
					low = minf(low, corner.y)
			_check(part.material_override != null and part.material_override == own._part(part.name).material_override, "lacquer of %s" % part.name)
		_check(share.y < 0.30 * (share.x + share.y), "%s: %.0f%% are not strokes" % [text, 100.0 * share.y / (share.x + share.y)])
		_check(low > -0.35 and low < 0.35, "%s stands on the board: %.2f" % [text, low])
		_check(share.z <= 24000, "%s has %d triangles" % [text, share.z])
		own.free()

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
