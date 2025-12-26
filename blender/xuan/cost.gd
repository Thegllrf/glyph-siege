extends SceneTree
# What the player's machine costs: the real battle with 100 more enemies on the board.
# godot --path game --resolution 1600x900 --disable-vsync --fixed-fps 60 -s ../blender/xuan/cost.gd -- <車|馬|炮> [none]
# "none" hides the machine. The window must stay visible.
const FRAMES := 60
const DRAWS := 10

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	seed(411)
	var args := OS.get_cmdline_user_args()
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	app._select_chassis(args[0])
	app.start(app.SIEGE)
	for i in 100:
		var foe: Node3D = app.factory.make(["尸", "死", "刀"][i % 3])
		app.add_child(foe)
		foe.position = Vector3((i % 20) * 1.1 - 10.5, 0, (i / 20) * 1.6 - 9.0)
	if args.size() > 1:
		app.chassis.get_node("Chassis").hide()
	for i in 90:
		await process_frame
	# The display caps the frame rate, so every frame is drawn DRAWS times without showing it.
	var each: Array[float] = []
	for i in FRAMES:
		await process_frame
		if paused:
			app._action("resume")
		var before := Time.get_ticks_usec()
		for k in DRAWS:
			RenderingServer.force_draw(false)
		each.append((Time.get_ticks_usec() - before) / 1000.0 / DRAWS)
	print("COST %s %s  one picture %.2f ms  draws %d  triangles %d" % [args[0], args[1] if args.size() > 1 else "",
		_middle(each),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	quit()

func _middle(list: Array[float]) -> float:
	list.sort()
	return list[list.size() / 2]
