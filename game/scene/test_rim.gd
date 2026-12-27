extends SceneTree
## The stone around the board is made once and without a mountain of memory, because the title is built again
## after every game and a browser never gives memory back.
## godot --headless --path game -s res://scene/test_rim.gd

const Rim := preload("res://scene/rim.gd")
const Evening := preload("res://scene/evening.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var evening := Evening.new()
	var courts: Array[Node3D] = [Node3D.new(), Node3D.new()]
	var most := Performance.get_monitor(Performance.MEMORY_STATIC_MAX)
	for court in courts:
		root.add_child(court)
		Rim.new().build(court, evening)
	var rose := (Performance.get_monitor(Performance.MEMORY_STATIC_MAX) - most) / 1e6
	var stone: Mesh = courts[0].get_node("Rim").mesh
	var lists := stone.surface_get_arrays(0)
	var fine: bool = courts[1].get_node("Rim").mesh == stone and courts[1].get_node("Banners").mesh == courts[0].get_node("Banners").mesh
	fine = fine and rose < 40.0 and lists[Mesh.ARRAY_INDEX].size() == 238080 and lists[Mesh.ARRAY_VERTEX].size() < 150000
	print("%s: %d corners, %.1f MB at once" % ["PASS" if fine else "FAIL", lists[Mesh.ARRAY_VERTEX].size(), rose])
	for court in courts:
		court.free()
	evening.free()
	quit(int(not fine))
