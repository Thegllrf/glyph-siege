extends SceneTree
# What the player's machine costs: the real battle with 100 more enemies, at four times the pixels.
# godot --path game --position 30,40 --fixed-fps 60 -s ../blender/xuan/cost.gd -- <車|馬|炮> [30]
# The number adds that many machines: the difference to a run with 0, divided by it, is the cost
# of one. The window must stay visible. Compare runs only on a quiet computer.
const FRAMES := 400

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(411)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var args := OS.get_cmdline_user_args()
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	app._select_chassis(args[0])
	app.start(app.SIEGE)
	# The game lowers the resolution when it is slow, that would hide the difference.
	for node in app.find_children("*", "Node", true, false):
		if node.has_method("feel"):
			node.set_process(false)
	root.scaling_3d_scale = 2.0
	for i in 100:
		var foe: Node3D = app.factory.make(["尸", "死", "刀"][i % 3])
		app.add_child(foe)
		foe.position = Vector3((i % 20) * 1.1 - 10.5, 0, (i / 20) * 1.6 - 9.0)
	var more := int(args[1]) if args.size() > 1 else 0
	for i in more:
		var copy: Node3D = app.factory.make(args[0])
		app.add_child(copy)
		copy.position = Vector3((i % 6) * 3.4 - 8.5, 0, (i / 6) * 2.6 - 6.0)
	for i in 90:
		await process_frame
	var spent: Array[float] = []
	for i in FRAMES:
		if paused:
			app._action("resume")
		var since := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		spent.append((Time.get_ticks_usec() - since) / 1000.0)
	spent.sort()
	print("COST %s +%d  median %.2f ms  fastest tenth %.2f ms  scale %.1f  draws %d  triangles %d k" % [args[0], more,
		spent[FRAMES / 2], spent[FRAMES / 10], root.scaling_3d_scale,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
	quit()
