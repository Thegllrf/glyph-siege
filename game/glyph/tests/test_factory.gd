extends SceneTree

const Factory := preload("res://glyph/factory.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1

func _run() -> void:
	for text in ["弓", "引", "口", "刀", "光", "火", "甲", "奶奶", "熙", "区", "雨", "鸡"]:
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
		_check(unit.has_node("Skirt") == (text not in ["弓", "引", "光", "火"]), "Wrong unit class for " + text)
		_check(unit.name == "Glyph_" + text, "Unexpected fallback for " + text)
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
		if text in ["光", "火", "甲"]:
			_check(armor.mesh.get_surface_count() == 6, "Missing emitter or casing for " + text)
			_check(armor.global_position.y > 1.0, "New glyph too close to floor")
		unit.free()
		duplicate_unit.free()
	print("Glyph factory test failures: ", failures)
	quit(1 if failures else 0)
