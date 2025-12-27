extends SceneTree
# The three machines side by side on the board, for the blockout.
# godot --path game --resolution 1920x1080 -s ../blender/art2-b/look.gd -- <folder> <what>...
const Skins := preload("res://art2b/skins.gd")
var folder: String
var app
var cam := Camera3D.new()

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.content_scale_size = Vector2i(1920, 1080)
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label)

func _make(name: String, at: Vector3, turn := 0.0) -> Node3D:
	var node: Node3D = load("res://art2b/%s.glb" % name).instantiate()
	Skins.dress(node, name)
	if name == "death":
		for part: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			part.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	root.add_child(node)
	node.position = at
	node.rotation.y = turn
	return node

func _aim(from: Vector3, to: Vector3, fov: float) -> void:
	cam.look_at_from_position(from, to)
	cam.fov = fov

func _run() -> void:
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 10:
		await process_frame
	app.arena.deploy()
	for child in app.get_children():
		if child is CanvasLayer:
			child.hide()
	root.add_child(cam)
	cam.current = true
	cam.far = 175
	for i in 10:
		await process_frame
	for what in OS.get_cmdline_user_args().slice(1):
		var made: Array[Node3D] = []
		match what:
			"blockout":
				made = [_make("chariot", Vector3(-5.6, 0, 2)), _make("death", Vector3(3.2, 0, -1)), _make("corpse", Vector3(-1.2, 0, 4.4))]
				_aim(Vector3(-.5, 2.4, 14.5), Vector3(-.5, 2.9, 0), 46)
				await _shot("blockout_front")
				_aim(Vector3(11, 5.2, 12.5), Vector3(-1.0, 2.2, 1), 40)
				await _shot("blockout_side")
			"game":
				made = [_make("chariot", Vector3(0, 0, 0)), _make("death", Vector3(6, 0, -4))]
				for i in 24:
					made.append(_make("corpse", Vector3(-9 + (i % 8) * 1.7, 0, -7 + (i / 8) * 1.9)))
				_aim(Vector3(0, 16.8, 16.6), Vector3(0, 16.8, 16.6) + Vector3(0, -sin(deg_to_rad(44)), -cos(deg_to_rad(44))), 40)
				await _shot("blockout_game")
				_aim(Vector3(0, 5.48, 12.2), Vector3(0, 5.48, 12.2) + Vector3(0, -sin(deg_to_rad(11)), -cos(deg_to_rad(11))), 48)
				await _shot("blockout_low")
			"turn":
				made = [_make("chariot", Vector3.ZERO)]
				for i in 4:
					made[0].rotation.y = [-.65, .8, 1.57, 3.7][i]
					_aim(Vector3(0, 2.6, 8.6), Vector3(0, 1.6, 0), 38)
					await _shot("turn_%d" % i)
			"zombie":
				made = [_make("corpse", Vector3(-1.5, 0, 0)), _make("corpse", Vector3(.7, 0, 0), .7), _make("corpse", Vector3(2.7, 0, 0), -.8)]
				_aim(Vector3(.6, 1.5, 5.4), Vector3(.6, .9, 0), 38)
				await _shot("zombie")
			"titan":
				made = [_make("death", Vector3(-4.2, 0, 0)), _make("death", Vector3(4.4, 0, 0), .75)]
				_aim(Vector3(0, 3.0, 17), Vector3(0, 3.2, 0), 42)
				await _shot("titan")
		for node in made:
			node.queue_free()
		await process_frame
	quit()
