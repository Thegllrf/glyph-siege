extends SceneTree
## Pictures of the scene in the real game, and what it costs. Needs a visible window.
## godot --path game --fixed-fps 60 --resolution 1600x900 -s res://scene/tests/preview_scene.gd -- <folder> [title] [rounds, for example 1,4,7,10]
## godot --path game --resolution 1600x900 -s res://scene/tests/preview_scene.gd -- <folder> cost
## Title shows every mech. Rounds are played and taken from both cameras. Cost prints draw calls and
## frame times with 100 still enemies, then the frame times while the evening changes.

var app: Node
var folder: String


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	seed(411)
	app = preload("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for wish in args.slice(1):
		if wish == "title":
			await _titles()
		elif wish == "cost":
			await _cost()
		else:
			await _rounds(wish)
	quit()


func _titles() -> void:
	for glyph in ["車", "馬", "炮"]:
		app._select_chassis(glyph)
		await _wait(30)
		await _shot("title-" + glyph)


func _rounds(list: String) -> void:
	app.start(app.SIEGE)
	for text in list.split(","):
		var number := int(text)
		while app.run.held < number - 1:
			_skip()
		app.arena.mood(number, 0)
		app.rack.swap(["車", "馬", "炮"][number % 3])
		app.pilot.position = Vector3(-3.6, 0, 3.6)
		app.pilot.wide = true
		app.pilot._blend = 1.0
		await _play(600 if number > 1 else 420)
		await _shot("%02d-high" % number)
		app.pilot.switch_view()
		await _play(70)
		app.arena.pulse(Color("3df5d8"))
		await _play(22)
		await _shot("%02d-low" % number)


func _cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	app.start(app.SIEGE)
	await _wait(5)
	for part in [app.waves, app.siege, app.run]:
		part.set_physics_process(false)
	app.pilot.fire_interval = 9999.0
	app.pilot._cooldown = 9999.0
	for i in 100:
		app.waves._deploy(Vector3(-13 + (i % 10) * 2.8, 0, -13 + (i / 10) * 2.6), i % 7 == 0, i % 11 == 0)
	for wide in [true, false]:
		app.pilot.wide = wide
		app.pilot._blend = float(wide)
		await _wait(90)
		await _measure("high camera" if wide else "low camera")
	for number in [10, 1]:
		app.arena.mood(number, 3)
		await _measure("evening moves to round %d" % number)


func _measure(label: String) -> void:
	var times: Array[float] = []
	var last := Time.get_ticks_usec()
	for i in 240:
		await _wait(1)
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
	times.sort()
	print("%s: %d draw calls, frame %.1f ms, p95 %.1f, longest %.1f" % [label,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		times[120], times[228], times[-1]])


func _play(frames: int) -> void:
	for i in frames:
		_wake()
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		await physics_frame


func _wait(frames: int) -> void:
	for i in frames:
		_wake()
		await process_frame


# The game pauses itself when its window loses the focus.
func _wake() -> void:
	if app.mode == app.Mode.PAUSED:
		app._action("resume")


func _shot(label: String) -> void:
	for i in 4:
		_wake()
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label)


func _skip() -> void:
	app.run._physics_process(99)
	while app.siege.step == 1:
		app.siege._learn(0)
	app.forge.credit(400)
	for i in 4:
		app.siege._buy(i)
	app.siege.leave()
