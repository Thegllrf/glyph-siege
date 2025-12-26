extends SceneTree

const Factory := preload("res://glyph/factory.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _run() -> void:
	for text in ["車", "馬", "炮", "尸", "死", "弓", "引", "口", "刀", "光", "火", "甲", "奶奶", "熙", "区", "雨", "鸡", "金", "木", "水", "土", "炎", "森"]:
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
		_check(armor.mesh.get_surface_count() >= 3, "Missing parts")
		_check((armor.transform * armor.mesh.get_aabb().get_center()).is_zero_approx(), "Uncentered visual")
		_check(absf(size.y * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect silhouette height")
		_check(armor.global_position.y > 0.6, "Incorrect ground offset")
		_check(unit.has_node("Skirt") == (text not in ["車", "馬", "炮", "弓", "引", "光"]), "Wrong unit class for " + text)
		_check(unit.name == "Glyph_" + text, "Unexpected fallback for " + text)
		if text in ["車", "馬", "炮"]:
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
			_check_element(text, size * armor.scale.y, armor)
		if text in ["光", "甲"]:
			_check(armor.mesh.get_surface_count() == 6, "Missing emitter or casing for " + text)
			_check(armor.global_position.y > 1.0, "New glyph too close to floor")
		unit.free()
		duplicate_unit.free()
	print("Glyph factory test failures: ", failures)
	quit(1 if failures else 0)


func _check_element(text: String, size: Vector3, armor: MeshInstance3D) -> void:
	var large := text in ["炎", "森"]
	_check(size.y > Factory.HEIGHT["死"] if large else size.y < Factory.HEIGHT["死"], "Wrong size class for " + text)
	_check(size.x < (2.2 if large else 1.6), "Too wide for the spacing between enemies: " + text)
	_check(armor.mesh.get_surface_count() == 4, "Expected hull, plate, strip and visor for " + text)
	var triangles := 0
	for s in armor.mesh.get_surface_count():
		triangles += armor.mesh.surface_get_array_index_len(s) / 3
	_check(triangles > 500 and triangles < 2600, "Unexpected triangle count %d for %s" % [triangles, text])
	# Among the five element colours of the game, the plate is closest to its own.
	var hue := (armor.mesh.surface_get_material(1) as StandardMaterial3D).albedo_color.h
	var closest := ""
	var gap := 1.0
	for element in Wuxing.ELEMENTS:
		var distance := absf(hue - Wuxing.element_color(element).h)
		distance = minf(distance, 1.0 - distance)
		if distance < gap:
			gap = distance
			closest = element
	_check(closest == Wuxing.element_of(text), "%s looks like %s" % [text, closest])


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
