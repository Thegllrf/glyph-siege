extends SceneTree
# One machine, before and after, side by side in the real game, from both cameras.
# godot --path game --fixed-fps 60 --resolution 1600x900 -s ../blender/xuan/ranks_pair.gd -- <folder> [尸]
const Factory := preload("res://glyph/factory.gd")
var app

func _initialize() -> void:
	_run.call_deferred()

func _pass(frames: int) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")
		app.run.hp = 5

func _unit(text: String, at: Vector3, old: bool) -> void:
	var unit := Factory.make(text)
	if old:
		unit.get_node("Chassis/Armor").mesh = Factory.Ranks.new()._build(text, Factory.HEIGHT[text])
	unit.position = at
	app.arena.add_child(unit)
	app.pilot.register_foe(unit)

func _run() -> void:
	seed(411)
	var args := OS.get_cmdline_user_args()
	var text: String = args[1] if args.size() > 1 else "尸"
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 10:
		await process_frame
	app.selected = "馬"
	app.start(app.SIEGE)
	await _pass(20)
	app.waves.process_mode = Node.PROCESS_MODE_DISABLED
	for mob in get_nodes_in_group("mobs"):
		mob.queue_free()
	var hero: Vector3 = app.pilot.global_position
	for old in [true, false]:
		var way := -1.0 if old else 1.0
		_unit(text, hero + Vector3(way * 3.6, 0, 1.2), old)
		for i in 9:
			_unit(text, hero + Vector3(way * (3.0 + 1.75 * (i % 3) + .5 * (i / 3)), 0, -3.4 - 2.0 * (i / 3)), old)
	var both := Image.create_empty(1000, 860, false, Image.FORMAT_RGB8)
	for label in ["high", "low"]:
		await _pass(80)
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		shot.save_png(args[0].path_join(label + ".png"))
		shot.convert(Image.FORMAT_RGB8)
		both.blit_rect(shot, Rect2i(320, 165, 1000, 430) if label == "high" else Rect2i(320, 400, 1000, 430), Vector2i(0, 0 if label == "high" else 430))
		app.pilot.switch_view()
	both.save_png(args[0].path_join("both.png"))
	quit()
