extends SceneTree
## Pictures of the scene in the real game, and what it costs. Needs a visible window.
## godot --path game --fixed-fps 60 --resolution 1600x900 -s res://scene/tests/preview_scene.gd -- <folder> [title] [rounds, for example 1,4,7,10]
## godot --path game --resolution 1600x900 -s res://scene/tests/preview_scene.gd -- <folder> cost
## Title shows every mech. Every picture of a round comes with a small grey one, blurred and without HUD,
## and three numbers about the figures on the board. Rounds are played and taken from both cameras. Cost prints draw calls and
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
		await _play(900 if number > 1 else 420)
		await _shot("%02d-high" % number)
		await _contrast("%02d-high" % number)
		app.pilot.switch_view()
		await _play(70)
		app.arena.pulse(Color("3df5d8"))
		await _play(22)
		await _shot("%02d-low" % number)
		await _contrast("%02d-low" % number)


## How bright the figures are next to the bare board, and who owns the brightest twentieth.
func _contrast(label: String) -> void:
	var huds := app.find_children("*", "CanvasLayer", true, false).filter(func(hud: CanvasLayer) -> bool: return hud.visible)
	for hud: CanvasLayer in huds:
		hud.hide()
	app.arena.process_mode = Node.PROCESS_MODE_DISABLED
	var plain := await _grey()
	app.arena.environment.glow_enabled = false
	app.arena.evening.key_light.shadow_enabled = false
	var full := await _grey()
	app.waves.hide()
	app.pilot.hide()
	var bare := await _grey()
	app.waves.show()
	app.pilot.show()
	app.arena.environment.glow_enabled = true
	app.arena.evening.key_light.shadow_enabled = true
	app.arena.process_mode = Node.PROCESS_MODE_PAUSABLE
	for hud: CanvasLayer in huds:
		hud.show()
	var camera := root.get_camera_3d()
	var size := Vector2(plain.get_size())
	var figures: Array[float] = []
	var ground: Array[float] = []
	var all: Array[Vector2] = []
	for y in plain.get_height():
		for x in plain.get_width():
			var light := plain.get_pixel(x, y).r
			var on_figure := absf(full.get_pixel(x, y).r - bare.get_pixel(x, y).r) > .03
			if not on_figure:
				var at := Vector2(x + .5, y + .5) / size * Vector2(root.get_visible_rect().size)
				var ray := camera.project_ray_normal(at)
				var spot := camera.project_ray_origin(at) - ray * camera.global_position.y / minf(ray.y, -.001)
				if maxf(absf(spot.x), absf(spot.z)) > 14.3 or Vector2(spot.x, spot.z).length() < 1.8:
					continue
			(figures if on_figure else ground).append(light)
			all.append(Vector2(light, float(on_figure)))
	all.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x > b.x)
	var top := all.slice(0, all.size() / 20)
	var owned := 0.0
	for one in top:
		owned += one.y
	figures.sort()
	ground.sort()
	print("%s: figures %.3f (bright parts %.3f), board %.3f (bright parts %.3f), figures own %d%% of the brightest 5%%, and cover %d%%" % [label,
		_mean(figures), figures[figures.size() * 9 / 10], _mean(ground), ground[ground.size() * 9 / 10],
		roundi(100 * owned / top.size()), roundi(100.0 * figures.size() / all.size())])
	plain.resize(200, 112, Image.INTERPOLATE_LANCZOS)
	plain.resize(800, 450, Image.INTERPOLATE_CUBIC)
	plain.save_png(folder.path_join(label + "-grey.png"))


func _grey() -> Image:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.convert(Image.FORMAT_L8)
	image.resize(400, 225, Image.INTERPOLATE_BILINEAR)
	return image


func _mean(values: Array[float]) -> float:
	return values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / maxi(1, values.size())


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
