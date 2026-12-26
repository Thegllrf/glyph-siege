extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://swap/test_swap.gd

const Factory := preload("res://glyph/factory.gd")
const Rack := preload("res://swap/rack.gd")
const Strokes := preload("res://swap/strokes.gd")
const Tiles := preload("res://swap/tiles.gd")
const TIME := Rack.FOLD + Rack.UNFOLD

var failures := 0
var checks := 0
var world: Node3D
var pilot: Node3D
var rack: Rack
var changes: Array[String] = []


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		failures += 1


func _build(start: String) -> void:
	changes.clear()
	world = Node3D.new()
	root.add_child(world)
	pilot = preload("res://pilot/pilot.tscn").instantiate()
	world.add_child(pilot)
	var built := Factory.make(start)
	pilot.add_child(built)
	rack = Rack.new()
	world.add_child(rack)
	rack.setup(pilot, Factory, start)
	rack.adopt(built)
	check(rack.chassis == built and rack.glyph == start, "Adopted mech in use")
	pilot.configure_view(start, rack.chassis, false)
	rack.changed.connect(func(glyph: String) -> void:
		changes.append(glyph)
		check(rack.glyph == glyph and rack.chassis.name.begins_with("Glyph_" + glyph), "State before the signal")
		pilot.configure_view(glyph, rack.chassis, pilot.wide))


func _shown() -> Array:
	return pilot.get_children().filter(func(node: Node) -> bool:
		return node.name.begins_with("Glyph_") and node.visible)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		check(_shown().size() == 1, "Exactly one mech is visible")


func _swap(glyph: String) -> bool:
	rack.cooldown = 0.0
	return rack.swap(glyph)


## The state that every sequence has to end with.
func _check_rest(glyph: String, what: String) -> void:
	check(rack.glyph == glyph and _shown() == [rack.chassis], what + ": the right mech is visible")
	check(rack._leaving == null, what + ": nothing is left to fold")
	var units := 0
	for node in pilot.get_children():
		units += int(node.name.begins_with("Glyph_"))
	check(units == Rack.GLYPHS.size(), what + ": every mech once")
	for text in Rack.GLYPHS:
		var mech: Rack.Mech = rack._mechs[text]
		check(mech.unit.position == Vector3.ZERO, what + ": in place")
		check(mech.unit.can_process() == (text == glyph), what + ": hidden mechs stand still")
		for stroke in mech.strokes:
			check(stroke.visible != mech.loose, what + ": only cut strokes are hidden")
		for limb in mech.limbs:
			# The drive changes the length of the flames.
			check(limb.name.begins_with("Jet") or limb.scale.is_equal_approx(Vector3.ONE), what + ": limbs have their size")
		if not mech.loose:
			for i in mech.strokes.size():
				var rest: Transform3D = mech._level(mech.strokes[i], 1.0) * Transform3D(Basis.IDENTITY, mech.places[i])
				var off := (rest.affine_inverse() * mech.strokes[i].transform).basis
				# The gallop of 馬 fades out for a moment longer.
				check(mech.strokes[i].position.is_equal_approx(rest.origin) and off.x.x > 0.9998 and off.y.y > 0.9998 and off.z.z > 0.9998, what + ": strokes are in place")
			for i in mech.limbs.size():
				check(mech.limbs[i].position.is_equal_approx(mech.hinges[i]), what + ": limbs are in place")
	var drive: Factory.Drive = rack.chassis.drive
	if drive.deployment == 0.0:
		check(drive.rails[1].position.distance_to(drive.sockets[1]) < 0.09, what + ": rails are back")


func _strokes() -> void:
	for text in Rack.GLYPHS:
		var unit := Factory.make(text)
		var own := Strokes.own(unit.get_node("Chassis/Armor"))
		if own:
			check(own.size() == Strokes.PATHS.get(text, own).size(), "One part per stroke " + text)
			unit.free()
			continue
		var armor: Mesh = unit.get_node("Chassis/Armor").mesh
		var pieces := Strokes.cut(text, armor)
		check(pieces.size() == Strokes.PATHS[text].size(), "One mesh per stroke " + text)
		check(pieces == Strokes.cut(text, armor), "Cut once " + text)
		var corners := 0
		for piece: ArrayMesh in pieces:
			check(piece.get_surface_count() >= 5, "No stroke is bare " + text)
			for s in piece.get_surface_count():
				corners += piece.surface_get_array_index_len(s)
		for s in armor.get_surface_count():
			corners -= armor.surface_get_array_index_len(s)
		check(corners == 0, "Every triangle belongs to one stroke " + text)
		unit.free()


func _rules() -> void:
	_build("馬")
	_check_rest("馬", "Start")
	check(not rack.swap("馬") and not rack.swap("卒") and not rack.swap("") and not rack.cycle(Rack.GLYPHS.size()), "Same or unknown mech")
	check(changes.is_empty() and rack.cooldown == 0.0, "Refused without effect")
	paused = true
	check(not rack.swap("車"), "No change in a pause")
	paused = false
	var tick := Engine.get_physics_frames()
	check(rack.swap("車") and changes == ["車"], "Changed at once")
	check(is_equal_approx(rack.cooldown, Rack.COOLDOWN) and not rack.swap("炮"), "Cooldown")
	rack.chassis.recoil(Vector3.RIGHT)
	await _wait(ceili(0.35 * 60.0))
	_check_rest("車", "Changed")
	while rack.cooldown > 0.0:
		check(not rack.swap("炮"), "Still on cooldown")
		await physics_frame
	check(absf(Engine.get_physics_frames() - tick - Rack.COOLDOWN * 60.0) <= 2.0, "Length of the cooldown")
	check(rack.cycle(-1) and rack.glyph == "象", "Backwards from the first to the last")
	rack.cooldown = 0.0
	check(rack.cycle(1) and rack.glyph == "車", "Forwards from the last to the first")
	await _wait(30)
	_check_rest("車", "Changed back while folding")
	check(changes == ["車", "象", "車"], "One signal per change")
	world.free()
	check(not is_instance_valid(rack), "Freed")


func _sequences() -> void:
	_build("車")
	# Three quick changes, at every point of the transformation.
	for gap in [0, 1, 4, 7, 8, 9, 14, 19, 20]:
		for glyph in ["馬", "炮", "象", "車"]:
			check(_swap(glyph), "Quick change")
			await _wait(gap)
		await _wait(25)
		_check_rest("車", "Three quick changes %d" % gap)
	# The camera changes in the middle: both mechs keep the tilt.
	check(_swap("馬"), "Change with the camera")
	pilot.switch_view()
	for i in 5:
		await _wait(1)
		var tilt: float = pilot._mount.rotation.x
		check(absf(_shown()[0].get_node("Chassis").rotation.x - tilt) < 0.1, "Tilt of the visible mech")
	await _wait(60)
	check(pilot.wide and is_equal_approx(rack.chassis.get_node("Chassis").rotation.x, deg_to_rad(-32.0)), "High view")
	_check_rest("馬", "Change with the camera")
	# Pause in the middle of both halves.
	for gap in [4, 13]:
		var next := "炮" if rack.glyph == "馬" else "馬"
		check(_swap(next), "Change before a pause")
		await _wait(gap)
		var age := rack._age
		var left := rack.cooldown
		var pose: Transform3D = rack._mechs[next].strokes[0].transform
		paused = true
		await _wait(30)
		check(rack._age == age and rack.cooldown == left and rack._mechs[next].strokes[0].transform == pose, "Pause stops the change")
		check(not rack.cycle(1), "No change in a pause")
		paused = false
		await _wait(25)
		_check_rest(next, "After a pause")
	# Death and a change in the same step, in both orders.
	paused = true
	check(not _swap("車"), "Death first")
	await _wait(5)
	paused = false
	check(_swap("車"), "Change first")
	paused = true
	await _wait(5)
	check(rack.glyph == "車", "The change counts")
	world.free()
	paused = false


func _evolve() -> void:
	for gap in [0, 3, 10]:
		_build("車")
		await _wait(3)
		rack.empower()
		await _wait(gap)
		check(_swap("炮"), "Change while evolving")
		var before: float = rack._mechs["車"].unit.drive.deployment
		await _wait(9)
		check(rack.chassis.drive.deployment >= before, "Evolution goes on, it does not start again")
		await _wait(60)
		check(rack.chassis.drive.deployment == 1.0, "Evolved after the change")
		_check_rest("炮", "Change while evolving")
		check(_swap("馬"), "Third mech")
		await _wait(9)
		check(rack.chassis.drive.charged and rack.chassis.drive.deployment == 1.0, "The others are evolved at once")
		world.free()
	# Evolution in the middle of a change.
	_build("車")
	check(_swap("馬"), "Change before evolving")
	await _wait(3)
	rack.empower()
	await _wait(70)
	check(rack.chassis.drive.deployment == 1.0, "Evolved during the change")
	_check_rest("馬", "Evolved during the change")
	world.free()


## The main scene is freed and built again when a run restarts.
func _restart() -> void:
	await process_frame
	var nodes := Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
	for gap in [0, 4, 12]:
		_build("炮")
		check(_swap("車"), "Change before a restart")
		await _wait(gap)
		world.queue_free()
		await process_frame
		await process_frame
	check(Performance.get_monitor(Performance.OBJECT_NODE_COUNT) == nodes, "No nodes left")
	check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "No orphans")
	_build("炮")
	_check_rest("炮", "After a restart")
	check(rack.cooldown == 0.0, "Fresh cooldown")
	pilot.free()
	check(not rack.swap("車"), "No pilot, no change")
	await process_frame
	world.free()


func _tiles() -> void:
	var tiles := Tiles.new()
	root.add_child(tiles)
	check(tiles.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Clicks pass through")
	for glyph in Rack.GLYPHS:
		for left in [Rack.COOLDOWN, 0.7, 0.0, -1.0, 9.0]:
			tiles.show_state(glyph, left)
			await process_frame
			check(tiles._active == Rack.GLYPHS.find(glyph) and tiles._filled >= 0.0 and tiles._filled <= 1.0, "Tile state")
	tiles.free()


func _test() -> void:
	for action in ["move_left", "move_right", "move_up", "move_down"]:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
	check(TIME < 0.35, "Short transformation")
	_strokes()
	await _rules()
	await _sequences()
	await _evolve()
	await _restart()
	await _tiles()
	print("SWAP ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
