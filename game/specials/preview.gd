extends SceneTree
## Pictures of a rare enemy in the running game, from both cameras and close up. Needs a window.
## godot --path game -s res://specials/preview.gd -- 奶奶 <folder> [times=0.3,1.2,2.0] [hits=2.5] [end=9] [film]
## mech=象: the machine of the player, which is also shown close up, at the same distance, for comparison.
## hits: seconds at which it loses all it may lose. film: 30 pictures a second from a camera that goes along,
## while the player chases it (start Godot with --fixed-fps 60). lod: how early it gets simpler with the distance.
## duel: the film shows the game as the player sees it. keys=11,13: seconds at which F is pressed.
## hit: what each hit takes. back: distance of the close picture. face=3.4: one more picture, from near, at this height.
const Rare := preload("res://specials/rare.gd")
var app: Node
var folder := ""
var opt := {"times": "0.3,1.2,2.2", "hits": "", "end": "6", "film": "", "mech": "馬", "lod": "", "face": "", "back": "8.0", "hit": "999", "duel": "", "keys": ""}

func _initialize() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true) # Keys typed elsewhere stay there.
	_run.call_deferred()

func _shoot(label: String) -> void:
	await process_frame
	RenderingServer.force_draw(false) # Also when other windows cover this one.
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))

# Everything in `away` would stand in front of it.
func _close(lens: Camera3D, at: Vector3, label: String, away: Array) -> void:
	var usual := root.get_camera_3d()
	lens.global_position = at + Vector3(0.9, 2.6, float(opt.back))
	lens.look_at(at + Vector3.UP * (1.6 + 0.12 * (float(opt.back) - 8.0)))
	lens.current = true
	for other: Node in away:
		other.hide()
	await process_frame
	await _shoot(label)
	if opt.face:
		lens.global_position = at + Vector3(0.5, float(opt.face) + 0.3, 3.4)
		lens.look_at(at + Vector3.UP * float(opt.face))
		await process_frame
		await _shoot(label.replace("-close", "-face"))
	for other: Node in away:
		other.show()
	usual.current = true

# The game pauses by itself when its window is not in front.
func _resume() -> void:
	if app.mode == app.Mode.PAUSED:
		app._action("resume")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[1]
	for arg in args.slice(2):
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1) if "=" in arg else "1"
	seed(5)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = opt.mech
	app.start(app.SIEGE)
	app.pilot.global_position = Vector3(-6, 0, 8)
	app.pilot.reach = func() -> float: return 0.0 # He holds his fire.
	for i in 40:
		_resume()
		await physics_frame
	var foe := Rare.new()
	app.waves.add_child(foe)
	foe.global_position = app.pilot.global_position + Vector3(5.6, 0, -4.6)
	if opt.duel: # As in the game: it hits, the panel shows it, and the player's own camera looks on.
		foe.global_position = app.pilot.global_position + Vector3(3.3, 0, -2.6)
		foe.contact.connect(app.waves._on_contact)
		app.waves.rare_arrived.emit(foe, args[0], 1)
		app.pilot.switch_view()
		app.pilot._blend = 0.0
	foe.deploy(args[0], app.pilot)
	var close := Camera3D.new()
	close.fov = 32.0
	root.add_child(close)
	var times: Array = Array(opt.times.split(",", false)).map(func(t: String) -> float: return float(t))
	var hits: Array = Array(opt.hits.split(",", false)).map(func(t: String) -> float: return float(t))
	var at := foe.global_position
	await _close(close, app.pilot.global_position, opt.mech + "-close", [app.overlay, app.run, foe])
	var lens := at
	for frame in int(float(opt.end) * 60):
		_resume()
		if opt.lod and is_instance_valid(foe):
			for part: Node in foe.find_children("*", "MeshInstance3D", true, false):
				part.lod_bias = float(opt.lod)
		app.run.hp = app.run.max_hp
		if is_instance_valid(foe) and foe.is_inside_tree():
			at = foe.global_position
			if hits and frame >= hits[0] * 60:
				hits.pop_front()
				foe.take_hit(int(opt.hit))
		await physics_frame
		if opt.film:
			app.waves.set_physics_process(false) # Nobody else comes.
			for other: Node in get_nodes_in_group("mobs"):
				if other != foe:
					other.free()
			for time: String in opt.keys.split(",", false):
				if frame == int(float(time) * 60):
					var event := InputEventKey.new()
					event.keycode = KEY_F
					event.pressed = true
					root.push_input(event, true)
			if opt.duel:
				if is_instance_valid(foe) and foe.glyph == "鸡":
					app.run.invulnerable = 0.0
				if frame % 2 == 0:
					await _shoot("film-%04d" % (frame / 2))
				continue
			if is_instance_valid(foe) and foe.alive:
				foe._age = minf(foe._age, 3.0) # It may not leave the board.
				var near := 3.0 if frame > 170 and frame < 330 else 5.6
				app.pilot.global_position = app.pilot.global_position.lerp(at + Vector3(-0.75, 0, -0.65) * near, 0.05)
			lens = lens.lerp(at, 0.08)
			close.global_position = lens + Vector3(-0.4, 3.0, 9.6)
			close.look_at(lens + Vector3(-0.6, 1.3, 0.0))
			close.current = true
			for other: Node in [app.chassis, app.overlay, app.run, app.pilot]:
				other.hide()
			if frame % 2 == 0:
				await _shoot("film-%04d" % (frame / 2))
		if times and frame >= times[0] * 60:
			var label := "%s-%.1f" % [args[0], times.pop_front()]
			paused = true
			for wide in [false, true]:
				app.pilot.wide = wide
				app.pilot._blend = float(wide)
				app.pilot._follow(0.0)
				for mount: Node3D in app.pilot._foes:
					mount.rotation.x = deg_to_rad(-32.0 if wide else -9.0)
				await process_frame
				await _shoot(label + ("-high" if wide else "-low"))
				if is_instance_valid(foe) and foe.is_inside_tree(): # What it adds to a frame.
					var with := Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					foe.hide()
					for i in 3:
						await process_frame
					var without := Vector2(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
					foe.show()
					print("%s: %d triangles, %d draw calls (shadows included)" % [label + ("-high" if wide else "-low"), with.x - without.x, with.y - without.y])
				if not wide:
					await _close(close, at, label + "-close", [app.chassis, app.overlay, app.run])
			app.pilot.wide = false
			app.pilot._blend = 0.0
			paused = false
	quit()
