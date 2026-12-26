extends SceneTree
## godot --headless --path game --script res://phases/test_phases.gd

const Aura := preload("res://phases/aura.gd")
const Belt := preload("res://phases/belt.gd")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var belt := Belt.new()
	var aura := Aura.new()
	var inventory := [1, 2, 3, 4, 5]
	root.add_child(belt)
	root.add_child(aura)
	assert(belt.get_rect() == Rect2(485, 776, 630, 109))
	assert(belt.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(aura._seal.text == "金")
	for i in 5:
		inventory[i] += 2
		belt.refresh(i, inventory, 99 + i)
		aura.tune(i)
		await process_frame
		assert(aura._seal.text == "金木水火土"[i])
		assert(belt._active == i and belt._stock == inventory and belt._wallet == 99 + i)
		assert(aura.get_child_count() == 2)
		inventory[i] += 1
		assert(belt._stock[i] != inventory[i])
		belt.refresh(i, inventory, 99 + i)
		assert(belt._stock == inventory)
	aura._process(0.7)
	assert(aura._phase == 1.0)
	assert(aura._seal.scale.is_equal_approx(Vector3.ONE))
	aura.tune(4)
	assert(aura._phase == 0.0 and aura._seal.text == "土")
	print("Phase display checks passed")
	quit()
