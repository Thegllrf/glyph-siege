extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://swap/test_swap.gd

const Factory := preload("res://glyph/factory.gd")
const Rack := preload("res://swap/rack.gd")
const Body := preload("res://swap/body.gd")
const Tiles := preload("res://swap/tiles.gd")
const TIME := Rack.WAIT + Rack.RISE
const READABLE := 0.25

var failures := 0
var checks := 0
var world: Node3D
var pilot: Node3D
var rack: Rack
var rests := {} # Of every part, before the first change.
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
	rests.clear()
	for mech: Body in rack._mechs.values():
		for part in _parts(mech):
			rests[part] = part.transform
	pilot.configure_view(start, rack.chassis, false)
	rack.changed.connect(func(glyph: String) -> void:
		changes.append(glyph)
		check(rack.glyph == glyph and rack.chassis.name.begins_with("Glyph_" + glyph), "State before the signal")
		pilot.configure_view(glyph, rack.chassis, pilot.wide))


func _parts(mech: Body) -> Array:
	return mech.armor.find_children("*", "Node3D", true, false)


func _shown() -> Array:
	return rack._mechs.values().filter(func(mech: Body) -> bool: return mech.unit.visible)


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame
		for mech: Body in rack._mechs.values():
			check(mech.unit.visible == (mech.unit == rack.chassis or mech.moving), "Only a mech that folds up is visible beside the new one")


func _swap(glyph: String) -> bool:
	rack.cooldown = 0.0
	return rack.swap(glyph)


## The state that every sequence has to end with.
func _check_rest(glyph: String, what: String) -> void:
	check(rack.glyph == glyph and _shown() == [rack._mechs[glyph]] and rack.chassis == rack._mechs[glyph].unit, what + ": the right mech is visible")
	check(rack._moving.is_empty() and (rack._unseen.is_empty() or not rack._unseen[0].moving) and rack._open == 0.0 and pilot.get_node("Seal").scale == Vector3.ONE, what + ": nothing is left to fold")
	var units := 0
	for node in pilot.get_children():
		units += int(node.name.begins_with("Glyph_"))
	check(units == Rack.GLYPHS.size(), what + ": every mech once")
	for text in Rack.GLYPHS:
		var mech: Body = rack._mechs[text]
		check(mech.unit.transform == Transform3D.IDENTITY, what + ": in place")
		check(mech.unit.can_process() == (text == glyph) and mech.drive.is_processing(), what + ": hidden mechs stand still")
		check(not mech.drive.packed, what + ": the weapon is out")
		for stroke in mech.strokes:
			check(stroke.visible, what + ": strokes are visible")
		if mech.drive.deployment > 0.0:
			continue
		for part in _parts(mech):
			var rest: Transform3D = rests[part]
			# The last lock and shots push the weapon back and open the joints of the strokes. The dots of 馬 stand on its legs.
			var free: bool = part in mech.drive.places or (part in mech.drive.homes or part.name.begins_with("Rail")) and mech.drive.kick > 0.0
			check(free or part.position.distance_to(rest.origin) < 0.02, "%s: %s is in place" % [what, part.name])
			check(part.name.begins_with("Jet") or part.scale.distance_to(rest.basis.get_scale()) < 0.001, "%s: %s has its size" % [what, part.name])


## All twelve changes: how soon the new character is complete, and that the old machine is gone by then.
func _characters() -> void:
	_build("車")
	for from in Rack.GLYPHS:
		for to in Rack.GLYPHS:
			if from == to:
				continue
			if rack.glyph != from:
				_swap(from)
				await _wait(30)
			var what: String = from + " to " + to
			seed(7)
			check(_swap(to), what)
			var mech: Body = rack._mechs[to]
			var most := 0
			for i in floori(READABLE * 60.0) + 1:
				most = maxi(most, rack._flight._pieces.size())
				await _wait(1)
			check(most == maxi(mech.strokes.size(), rack._mechs[from].strokes.size()), what + ": every stroke has a way")
			check(_shown() == [mech], what + ": the old machine is gone")
			for i in mech.strokes.size():
				var at := mech.plate * mech.strokes[i].transform
				check(mech.strokes[i].visible and at.origin.distance_to(mech.homes[i].origin) < 0.12, what + ": the character is complete")
			await _wait(ceili((TIME - READABLE) * 60.0) + 1)
			_check_rest(to, what)
			var dice := randi()
			seed(7)
			check(dice == randi(), what + ": no random numbers")
	world.free()


## Folded up a machine is below the ground, whole. Its shots leave from where the character is.
func _folded() -> void:
	_build("車")
	for text in Rack.GLYPHS:
		var mech: Body = rack._mechs[text]
		mech.show(true)
		mech.start()
		mech.amount = 0.0
		mech.drive.packed = true
		mech.step(0.0)
		var top := -9.0
		for part: MeshInstance3D in mech.armor.find_children("*", "MeshInstance3D", true, false) + [mech.armor]:
			if part in mech.strokes:
				continue
			var points: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			for i in range(0, points.size(), 5):
				top = maxf(top, (part.global_transform * points[i]).y)
		print("%s folded: %.2f m" % [text, top])
		check(top < 0.0, text + " is below the ground")
		check(mech.unit.muzzle().distance_to(pilot.global_position + Vector3.UP * 1.7) < 0.6, text + " shoots from the middle")
		mech.finish()
		mech.show(text == "車")
	_check_rest("車", "Folded and back")
	world.free()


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
	await _wait(ceili(TIME * 60.0) + 1)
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
	for gap in [0, 1, 3, 5, 7, 8, 9, 11, 14, 19, 24, 27, 30]:
		for glyph in ["馬", "炮", "象", "車"]:
			check(_swap(glyph), "Quick change")
			await _wait(gap)
		await _wait(30)
		_check_rest("車", "Three quick changes %d" % gap)
	# There and back.
	for gap in [0, 2, 5, 9, 13, 20, 26]:
		_swap("象")
		await _wait(gap)
		_swap("車")
		await _wait(30)
		_check_rest("車", "Back after %d" % gap)
	# The camera changes in the middle: both mechs keep the tilt.
	check(_swap("馬"), "Change with the camera")
	pilot.switch_view()
	for i in 5:
		await _wait(1)
		var tilt: float = pilot._mount.rotation.x
		for mech in _shown():
			check(absf(mech.mount.rotation.x - tilt) < 0.1, "Tilt of the visible mechs")
	await _wait(60)
	check(pilot.wide and is_equal_approx(rack.chassis.get_node("Chassis").rotation.x, deg_to_rad(-32.0)), "High view")
	_check_rest("馬", "Change with the camera")
	# Pause in the middle of both halves.
	for gap in [4, 13]:
		var next := "炮" if rack.glyph == "馬" else "馬"
		check(_swap(next), "Change before a pause")
		await _wait(gap)
		var age: float = rack._mechs[next].amount
		var left := rack.cooldown
		var pose: Transform3D = rack._mechs[next].strokes[0].transform
		paused = true
		await _wait(30)
		check(rack._mechs[next].amount == age and rack.cooldown == left and rack._mechs[next].strokes[0].transform == pose, "Pause stops the change")
		check(not rack.cycle(1), "No change in a pause")
		paused = false
		await _wait(30)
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
		check(rack.chassis.drive.charged and rack.chassis.drive.deployment == 1.0, "The others are evolved at once")
		await _wait(9)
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
	# In the first frames every other machine is drawn once below the ground.
	for mech: Body in rack._mechs.values():
		for stroke in mech.strokes:
			stroke.material_overlay = ShaderMaterial.new()
			stroke.material_overlay.shader = preload("res://pilot/through.gdshader")
			stroke.tree_exiting.connect(stroke.set_material_overlay.bind(null))
	for frames in 5:
		await _wait(1)
		check(_shown().size() == (2 if frames < 3 else 1), "Drawn in advance")
		for mech: Body in rack._mechs.values():
			for stroke in mech.strokes:
				var strength: Variant = stroke.material_overlay.get_shader_parameter(&"strength")
				check(strength == (0.0 if mech in rack._unseen.slice(0, 1) else null), "Nothing shines through the ground")
	_check_rest("炮", "Drawn in advance")
	pilot.free()
	check(not rack.swap("車"), "No pilot, no change")
	await process_frame
	world.free()


## On the title there is no cooldown. Quick presses do not wait for each other.
func _title() -> void:
	_build("車")
	rack.rest = 0.0
	rack.pace = 0.5
	for gap in [0, 1, 2, 6, 11, 17]:
		for press in 7:
			check(rack.cycle(1), "Every press counts")
			await _wait(gap)
		await _wait(ceili(TIME * 60.0) + 1)
		_check_rest(rack.glyph, "Quick presses %d" % gap)
	check(rack.cycle(1), "One press")
	await _wait(ceili(TIME * 60.0) + 1)
	check(rack._moving.size() == 1, "Slower on the title")
	await _wait(ceili(TIME * 60.0) + 1)
	_check_rest(rack.glyph, "One press")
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
	check(TIME <= 0.46, "Short transformation")
	_folded()
	await _characters()
	await _rules()
	await _sequences()
	await _evolve()
	await _restart()
	await _title()
	await _tiles()
	print("SWAP ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
