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
	for text in ["弓", "引", "口", "刀", "光", "火", "甲"]:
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
		_check(armor.transform * armor.mesh.get_aabb().get_center() == Vector3.ZERO, "Uncentered visual")
		_check(absf(size.y * armor.scale.y - Factory.HEIGHT[text]) < 0.001, "Incorrect silhouette height")
		_check(armor.global_position.y > 0.6, "Incorrect ground offset")
		_check(unit.has_node("Skirt") == (text in ["口", "刀", "甲"]), "Wrong unit class for " + text)
		_check(unit.name == "Glyph_" + text, "Unexpected fallback for " + text)
		if text in ["光", "火", "甲"]:
			_check(armor.mesh.get_surface_count() == 6, "Missing emitter or casing for " + text)
			_check(armor.global_position.y > 1.0, "New glyph too close to floor")
		unit.free()
		duplicate_unit.free()
	print("Glyph factory test failures: ", failures)
	quit(1 if failures else 0)
