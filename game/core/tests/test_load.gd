extends SceneTree
# What a full round asks of the graphics card: the meshes and triangles in the scene of round 10 with its
# whole crowd, on each battlefield. Counted without drawing, so it is the same on every machine. The limits leave
# about 30 % above version 0.8.2; whoever needs more should first measure with pace.gd.
# godot --headless --fixed-fps 60 --path game -s res://core/tests/test_load.gd
const LIMITS := {"pieces": 340, "triangles": 450000, "pieces with a shadow": 120, "triangles with a shadow": 90000}
var failures := 0

func _initialize() -> void:
	_test.call_deferred()

func _play(app: Node, frames: int) -> void:
	for i in frames:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		await physics_frame

## Surfaces and triangles of everything visible below a node, then only of what casts a shadow.
func _count(node: Node) -> PackedInt32Array:
	var sum := PackedInt32Array([0, 0, 0, 0])
	for piece: GeometryInstance3D in node.find_children("*", "GeometryInstance3D", true, false):
		if not piece.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var copies := 1
		if piece is MeshInstance3D:
			mesh = piece.mesh
		elif piece is MultiMeshInstance3D and piece.multimesh:
			mesh = piece.multimesh.mesh
			copies = piece.multimesh.visible_instance_count
			copies = piece.multimesh.instance_count if copies < 0 else copies
		if not mesh or not copies:
			continue
		var triangles := mesh.get_faces().size() / 3 * copies
		var casts := piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in 4:
			sum[i] += (mesh.get_surface_count() if i % 2 == 0 else triangles) if i < 2 or casts else 0
	return sum

func _test() -> void:
	seed(411)
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = "馬"
	app.start(app.SIEGE)
	await _play(app, 30)
	while app.run.held < 9:
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()
	await _play(app, 900)
	var crowd := get_nodes_in_group("mobs")
	if crowd.size() < 40:
		failures += 1
		push_error("no crowd to count")
	for field in 3:
		app.arena.lay(field)
		var horizon: Node3D = load("res://core/drive/horizon.gd").new() # Left out without a window.
		app.arena.add_child(horizon)
		horizon.open(app.arena.environment)
		await process_frame
		var found := _count(root)
		print("field %d, %d enemies; %s" % [field, crowd.size(), found])
		for i in found.size():
			var name: String = LIMITS.keys()[i]
			if found[i] > LIMITS[name]:
				failures += 1
				push_error("field %d: %d %s, more than %d" % [field, found[i], name, LIMITS[name]])
		horizon.free()
	app.queue_free()
	await process_frame
	print("Load checks complete. Failures: ", failures)
	quit(1 if failures else 0)
