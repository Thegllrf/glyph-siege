extends SceneTree
# How long a frame of round 8 takes, with a real window and no limit on the frame rate.
# godot --path game --position 30,40 --fixed-fps 60 -s res://core/tests/pace.gd -- 馬 2
# The last number magnifies the 3D picture (up to 2, so four times the pixels). macOS never shows
# more than 120 pictures a second: a fast GPU needs the load, or every version reads 8.3 ms.
var app: Node

func _initialize() -> void:
	_measure.call_deferred()

func _play(frames: int) -> PackedFloat32Array:
	var spent := PackedFloat32Array()
	for i in frames:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		var since := Time.get_ticks_usec()
		await RenderingServer.frame_post_draw
		spent.append((Time.get_ticks_usec() - since) / 1000.0)
	spent.sort()
	return spent

func _measure() -> void:
	seed(411)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	var args := OS.get_cmdline_user_args()
	app.selected = args[0] if args else "馬"
	root.scaling_3d_scale = float(args[1]) if args.size() > 1 else 1.0
	app.start(app.SIEGE)
	await _play(30)
	while app.run.held < 7:
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()
	await _play(900)
	for view in ["first", "second"]:
		var spent := await _play(240)
		print("PACE %s view: median %.1f ms, slowest tenth %.1f ms, %d enemies, %d draw calls, %d k triangles" % [view,
			spent[120], spent[216], get_nodes_in_group("mobs").size(),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		app.pilot.switch_view()
	print("3D picture at ", root.scaling_3d_scale)
	quit()
