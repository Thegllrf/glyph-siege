extends SceneTree
# Frames of a left and a right shot in the real game, one row each, from both cameras.
# godot --path game --resolution 1600x900 --fixed-fps 60 -s ../blender/xuan/strip.gd -- <folder> [車|馬|炮] [interval]
const SIZE := Vector2i(400, 420)
var folder: String
var glyph := "車"
var interval := 0.39
var app
var fired := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.size() > 1: glyph = args[1]
	if args.size() > 2: interval = float(args[2])
	_run.call_deferred()

func _pass(frames: int) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")

func _run() -> void:
	seed(411)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 40:
		await process_frame
	app._select_chassis(glyph)
	app.start(app.SIEGE)
	app.pilot.fire.connect(func(_o, _d): fired += 1)
	for view in ["high", "low"]:
		await _pass(120)
		if interval != 0.39:
			app.pilot.fire_interval = interval
			await _pass(60)
		var sheet := Image.create(SIZE.x * 8, SIZE.y * 2, false, Image.FORMAT_RGB8)
		var row := 0
		for want in [0, 1]:
			var tries := 0
			while tries < 1500:
				var before := fired
				await process_frame
				tries += 1
				if paused: app._action("resume")
				if fired != before and (glyph != "車" or app.chassis.swinging == want) and app.pilot.fire_interval > 0.0:
					break
			for k in 8:
				await RenderingServer.frame_post_draw
				var full := root.get_texture().get_image()
				full.convert(Image.FORMAT_RGB8)
				var at: Vector2 = root.get_camera_3d().unproject_position(app.chassis.get_node("Chassis").global_position)
				var corner := Vector2i(at) - SIZE / 2
				sheet.blit_rect(full, Rect2i(corner, SIZE), Vector2i(SIZE.x * k, SIZE.y * row))
				for skip in (1 if k < 4 else 4):
					await process_frame
			row += 1
		sheet.save_png(folder.path_join("strip_%s_%s.png" % [{"車": "chariot", "馬": "horse", "炮": "cannon"}[glyph], view]))
		print(view, " fired ", fired)
		app.pilot.switch_view()
	quit()
