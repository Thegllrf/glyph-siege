extends SceneTree

const Factory := preload("res://glyph/factory.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
var failures := 0
var element_lamps := {}

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _run() -> void:
	for text in ["車", "馬", "炮", "象", "尸", "死", "弓", "引", "口", "刀", "光", "火", "甲", "奶奶", "熙", "区", "雨", "鸡", "金", "木", "水", "土", "炎", "森"]:
		var unit := Factory.make(text)
		var duplicate_unit := Factory.make(text)
		root.add_child(unit)
		root.add_child(duplicate_unit)
		var armor := unit.get_node("Chassis/Armor") as MeshInstance3D
		var copy := duplicate_unit.get_node("Chassis/Armor") as MeshInstance3D
		var size := armor.mesh.get_aabb().size
		print(text," | surfaces ", armor.mesh.get_surface_count(), " | height ", size.y * armor.scale.y)
		_check(armor.mesh.get_surface_count() <= 8, "Batching failed")
		_check(armor.mesh == copy.mesh, "Instances should reuse geometry")
		var jade := armor.has_node("Stroke_1")
		var ranked := Factory.Ranks.has(text)
		_check(armor.mesh.get_surface_count() == 1 if ranked else jade or armor.mesh.get_surface_count() >= 3, "Missing parts")
		if jade:
			_check(armor.position.length() < 0.1, "Uncentered visual")
			_check(absf(Factory.WRITTEN[text] * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect height of the character")
			_check(absf(armor.get_parent().altitude + Factory._sole(armor) * armor.scale.y - Factory.GAP[text]) < 0.001, "Feet of %s are not on the ground" % text)
		elif ranked:
			_check(armor.transform == Transform3D.IDENTITY, "Uncentered visual")
			_check(absf(armor.mesh.get_meta(&"character").y - Factory.HEIGHT[text]) < 0.001, "Incorrect height of the character")
		else:
			_check((armor.transform * armor.mesh.get_aabb().get_center()).is_zero_approx(), "Uncentered visual")
			_check(absf(size.y * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect silhouette height")
		_check(armor.global_position.y > 0.6, "Incorrect ground offset")
		_check(unit.has_node("Skirt") == (text not in ["車", "馬", "炮", "象", "弓", "引", "光"]), "Wrong unit class for " + text)
		_check(unit.name == "Glyph_" + text, "Unexpected fallback for " + text)
		if text in ["車", "馬", "炮", "象"]:
			if jade:
				_check_rig(text, unit, armor, copy)
			else:
				_check_drive(text, unit, armor, copy)
		if text in ["熙", "雨"]:
			_check(unit.has_method("set_lamps"), "Missing lamp controls")
			_check(armor.get_child_count() == 4, "Expected four indicators")
			for count in [4, 3, 2, 1, 0, 4]:
				unit.call("set_lamps", count)
				for i in 4:
					_check(armor.get_child(i).visible == (i < count), "Incorrect lamp count")
					_check(copy.get_child(i).visible, "Light changes leaked to another unit")
		if text == "奶奶":
			_check(size.x > 1.75 * size.y, "Expected twin silhouette")
		if text == "鸡":
			_check(size.x < 1.6 * size.y, "Expected one chicken glyph")
			var left := armor.get_node("WingL") as MeshInstance3D
			var right := armor.get_node("WingR") as MeshInstance3D
			_check(left.mesh == right.mesh, "Both wings should share a mesh")
			for wing in [left, right]:
				var start: Vector3 = wing.transform.basis.x
				wing.call("_process", 0.125)
				_check(absf(wing.transform.basis.x.x) > absf(start.x), "Wing did not open")
				wing.call("_process", 0.375)
				_check(not wing.is_processing(), "Wing should settle")
			_check(left.transform.basis.x.x < 0 and right.transform.basis.x.x > 0, "Wings should fan outward")
		if Factory.ELEMENT_COLORS.has(text):
			_check_element(text, armor.mesh.get_meta(&"character"), armor)
		if text == "光":
			_check(armor.mesh.get_surface_count() == 6, "Missing emitter or casing for " + text)
			_check(armor.global_position.y > 1.0, "New glyph too close to floor")
		unit.free()
		duplicate_unit.free()
	for i in Wuxing.ELEMENTS.size():
		for j in range(i + 1, Wuxing.ELEMENTS.size()):
			var a := Wuxing.ELEMENTS[i]
			var b := Wuxing.ELEMENTS[j]
			var diff := absf(element_lamps[a].h - element_lamps[b].h)
			diff = minf(diff, 1.0 - diff) * 360.0
			var floor_deg := 30.0 if (a == "火" and b == "土") or (a == "土" and b == "火") else 15.0
			_check(diff >= floor_deg, "Lamps of %s and %s are too close in hue (%.1f deg)" % [a, b, diff])
	print("Glyph factory test failures: ", failures)
	quit(1 if failures else 0)


func _check_element(text: String, size: Vector2, armor: MeshInstance3D) -> void:
	var large := text in ["炎", "森"]
	_check(size.y > Factory.HEIGHT["死"] if large else size.y < Factory.HEIGHT["死"], "Wrong size class for " + text)
	_check(size.x < (2.2 if large else 1.6), "Too wide for the spacing between enemies: " + text)
	var triangles := 0
	for s in armor.mesh.get_surface_count():
		triangles += armor.mesh.surface_get_array_len(s) / 3
	_check(triangles > 300 and triangles < 1800, "Unexpected triangle count %d for %s" % [triangles, text])
	# The lamp is the highest thing that glows. Among the five colours it is closest to its own.
	var arrays := armor.mesh.surface_get_arrays(0)
	var lamp := Color.BLACK
	var top := -INF
	for i in arrays[Mesh.ARRAY_VERTEX].size():
		if arrays[Mesh.ARRAY_TEX_UV][i].y > 0.9 and arrays[Mesh.ARRAY_VERTEX][i].y > top:
			top = arrays[Mesh.ARRAY_VERTEX][i].y
			lamp = arrays[Mesh.ARRAY_COLOR][i]
	var closest := ""
	var gap := 1.0
	for element in Wuxing.ELEMENTS:
		var distance := absf(lamp.linear_to_srgb().h - Wuxing.element_color(element).h)
		distance = minf(distance, 1.0 - distance)
		if distance < gap:
			gap = distance
			closest = element
	if text in Wuxing.ELEMENTS:
		element_lamps[text] = lamp.linear_to_srgb()
	_check(closest == Wuxing.element_of(text), "%s carries the lamp of %s" % [text, closest])


## The blades take turns, point into the aim in the frame of the shot and never jump in fast fire.
func _check_blades(unit: Node3D, drive: Factory.Rig) -> void:
	for beat: float in [0.39, 0.25, 0.08]:
		var before := -1
		for shot in 8:
			var aim := Vector3.BACK.rotated(Vector3.UP, 0.4 * sin(shot))
			unit.recoil(aim)
			_check(unit.swinging != before, "The same arm twice")
			before = unit.swinging
			var hand: Vector3 = drive.rails[before].global_position
			var blade: Vector3 = (unit.muzzle() - hand).normalized()
			_check(blade.dot(aim) > 0.8, "Blade is off the aim at %.2f s: %.2f" % [beat, blade.dot(aim)])
			var other: Vector3 = unit.muzzle(1 - before)
			for i in roundi(beat * 120.0):
				drive._process(1.0 / 120.0)
				if beat < 0.1 and shot > 5:
					_check(unit.muzzle(1 - before).distance_to(other) < 0.9, "The blade twitches")
				other = unit.muzzle(1 - before)
	drive._process(3.0)


## The first shot after a pause leaves the tip of the lance, on every side.
func _check_lance(unit: Node3D, drive: Factory.Rig) -> void:
	for pause: float in [1.5, 0.6, 0.2]:
		for turn in 8:
			unit.recoil(Vector3.LEFT)
			drive._process(pause)
			var aim := Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 8.0)
			unit.recoil(aim)
			var lance: Vector3 = unit.muzzle() - drive.rails[0].global_position
			lance.y = 0.0
			_check(lance.normalized().dot(aim) > 0.98, "Lance is off the aim, side %d after %.1f s" % [turn, pause])
	drive._process(3.0)


## The front feet of 象 come down in turn, and the other one is up before the next stamp.
func _check_feet(unit: Node3D, drive: Factory.Rig) -> void:
	var up := drive.rails[1].global_position.y
	for beat in 6:
		var foot := 1 - beat % 2
		unit.recoil(Vector3.RIGHT)
		_check(drive.active == foot, "The feet do not take turns")
		for i in 5:
			drive._process(1.0 / 60.0)
		_check(drive.rails[foot].global_position.y < up - 0.4, "Foot %d does not come down" % foot)
		for i in 22:
			drive._process(1.0 / 60.0)
		_check(drive.raised[1 - foot] > 0.9 and drive.raised[foot] == 0.0, "Foot %d is not ready" % (1 - foot))
	drive._process(3.0)
	drive._process(3.0)
	_check(absf(drive.rails[1].global_position.y - up) < 0.1, "The right foot is not up at rest") # It sways a little.


## Limbs by name, one surface per part, armour that opens, limbs that follow the movement.
func _check_rig(text: String, unit: Node3D, armor: MeshInstance3D, copy: MeshInstance3D) -> void:
	var drive := unit.drive as Factory.Rig
	var idle := copy.get_node("Drive") as Factory.Rig
	var triangles := 0
	var skins := {}
	for part: MeshInstance3D in armor.find_children("*", "MeshInstance3D", true, false) + [armor]:
		_check(part.mesh.get_surface_count() == 1, "One surface for %s of %s" % [part.name, text])
		skins[part.get_active_material(0)] = true
		triangles += part.mesh.surface_get_array_index_len(0) / 3
	_check(skins.size() <= 6, "Too many materials in " + text)
	_check(triangles <= 60000, "%d triangles in %s" % [triangles, text])
	_check(drive.emitters.size() > 0 and drive.emitters[0] != idle.emitters[0], "Reactor power leaked")
	_check(drive.iris.mesh == idle.iris.mesh, "Iris geometry isn't shared")
	_check(drive.plates.size() > 0, "Nothing opens in " + text)
	for plate in drive.plates:
		_check(plate.get_blend_shape_value(0) == 0.0, "%s starts open" % plate.name)
	var start := armor.transform
	var base_power := drive.emitters[0].emission_energy_multiplier
	var tilt := (unit.get_node("Chassis") as Node3D).rotation.x
	unit.call("recoil", Vector3.RIGHT)
	if text == "車":
		_check(armor.position.x > start.origin.x, "No step into the cut")
	elif text == "象":
		_check(armor.position.y < start.origin.y, "No weight in the stamp")
	else:
		_check(armor.position.x < start.origin.x, "Recoil didn't oppose aim")
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "Missing flash")
	drive._process(2.0)
	_check(armor.transform.is_equal_approx(start), "Recoil didn't settle")
	if text == "車":
		_check_blades(unit, drive)
	if text == "馬":
		_check_lance(unit, drive)
	if text == "象":
		_check_feet(unit, drive)
	# To the right: the machine leans into the movement and the legs stay behind.
	for i in 40:
		unit.position.x += Factory.Rig.TOP_SPEED / 60.0
		drive._process(1.0 / 60.0)
	_check(armor.rotation.z < -0.08, "No lean into the movement")
	_check(is_zero_approx(armor.rotation.x), "Leans to the wrong side")
	_check(drive.limbs["Head"].rotation.z > 0.0, "The head does not stay upright")
	for i in 120:
		drive._process(1.0 / 60.0)
	_check(armor.transform.is_equal_approx(start), "Does not come to rest")
	unit.call("empower")
	drive._process(0.31)
	drive._process(0.70)
	for plate in drive.plates:
		_check(plate.get_blend_shape_value(0) == 1.0, "%s stays closed" % plate.name)
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "No sustained boost")
	_check(not idle.charged and idle.plates[0].get_blend_shape_value(0) == 0.0, "Motion leaked between units")
	unit.call("empower")
	_check(drive.deployment == 1.0, "Upgrade replayed on repeat")
	_check((unit.get_node("Chassis") as Node3D).rotation.x == tilt, "Drive changed camera tilt")


func _check_drive(text: String, unit: Node3D, armor: MeshInstance3D, copy: MeshInstance3D) -> void:
	var drive := armor.get_node("Drive") as Factory.Drive
	var idle := copy.get_node("Drive") as Factory.Drive
	var start := armor.transform
	var rail := drive.rails[1].position
	var base_power := drive.emitters[0].emission_energy_multiplier
	var tilt := (unit.get_node("Chassis") as Node3D).rotation.x
	_check(drive.iris.mesh == idle.iris.mesh, "Iris geometry isn't shared")
	_check(drive.emitters[0] != idle.emitters[0], "Reactor power leaked")
	unit.call("recoil", Vector3.RIGHT)
	_check(armor.position.x < start.origin.x, "Recoil didn't oppose aim")
	_check(drive.rails[1].position.y < rail.y, "Rail didn't kick back")
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "Missing flash")
	if text == "馬":
		_check(drive.rails[0].position == drive.sockets[0], "Both barrels fired at once")
		unit.call("recoil", Vector3.FORWARD)
		_check(drive.rails[0].position != drive.sockets[0], "Barrels didn't alternate")
	drive._process(0.50)
	_check(armor.transform.is_equal_approx(start), "Recoil didn't settle")
	unit.call("empower")
	drive._process(0.31)
	_check(drive.rails[1].position.x > rail.x, "Slides stayed retracted")
	drive._process(0.70)
	_check(drive.fins[1].rotation.z > 0.83, "Fins failed to deploy")
	_check(drive.emitters[0].emission_energy_multiplier > base_power, "No sustained boost")
	_check(not idle.charged and idle.rails[1].position == rail, "Motion leaked between units")
	unit.call("empower")
	_check(drive.deployment == 1.0, "Upgrade replayed on repeat")
	_check((unit.get_node("Chassis") as Node3D).rotation.x == tilt, "Drive changed camera tilt")
