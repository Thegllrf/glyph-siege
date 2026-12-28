extends SceneTree
## Pictures of the great blows in a crowd that stands ready. Without a window: tools/quiet.py.
## godot --path game --fixed-fps 60 -s res://trial/strikes/preview_strikes.gd -- --shots=<folder> --what=blow --element=火
## what: blow, land, arm (the element comes at once, `--level` times, then the mech fights), rush (three blows in a second, again
## and again), cost (frame time without and with blows, no pictures; with --fixed-fps the frames follow each other without a pause). --view=low is the camera behind the mech.

const Trial := preload("res://trial/trial.gd")
const Drone := preload("res://wave/drone.gd")
const Wuxing := preload("res://wuxing/wuxing.gd")
const ORDER := ["火", "水", "木", "金", "土"]

var app: Node3D
var opt := {"shots": "", "what": "blow", "element": "火", "chassis": "車", "level": "1", "frames": "78", "every": "3", "foes": "40", "health": "4",
	"view": "high", "mood": "1", "second": "", "at": "", "name": "", "kin": "0", "blows": "1", "late": "0", "phone": "0"}
var dice := RandomNumberGenerator.new()


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		opt[arg.get_slice("=", 0).trim_prefix("--")] = arg.get_slice("=", 1)
	Trial.mech = opt.chassis
	seed(7)
	dice.seed = 7
	if opt.phone == "1": # As touch.gd does it: a long screen shows more at the sides.
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if opt.shots:
		DirAccess.make_dir_recursive_absolute(opt.shots)
	_go.call_deferred()


func _play(ticks: int) -> void:
	for i in ticks:
		app.run.hp = app.run.max_hp
		app.run.left = 99.0
		app.run.invulnerable = 9.0
		if app.keep:
			app.keep.repair(99)
		await physics_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(String(opt.shots).path_join(label + ".jpg"), 0.92)


## A crowd as in the fight: groups on the board around the mech, nobody within `clear` metres.
func _crowd(count: int, clear := 2.6, reach := 9.0) -> void:
	var here: Vector3 = app.pilot.global_position
	for i in count:
		var at := Vector3.ZERO
		for attempt in 30:
			var angle := dice.randf() * TAU
			at = here + Vector3(cos(angle), 0, sin(angle)) * lerpf(clear, reach, sqrt(dice.randf()))
			if app.waves._swarm.all(func(mob: Node3D) -> bool: return mob.global_position.distance_to(at) > 1.3):
				break
		var kind: String = "口"
		if i % 9 == 4:
			kind = "刀"
		elif i % 4 == 1 or int(opt.kin) and i % 2:
			kind = Wuxing.ELEMENTS[i % 5]
		var drone := Drone.new()
		app.waves.add_child(drone)
		drone.global_position = at
		app.waves.add_foe(drone)
		drone.deploy(kind == "刀", dice.randf_range(1.2, 1.8), false)
		drone.attune(kind if kind in Wuxing.ELEMENTS else "", int(opt.health))
		app.waves.spawned.emit(drone, kind)


func _go() -> void:
	app = load("res://trial/trial.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	await _play(4)
	app.waves.dry_up()
	app.arena.mood(int(opt.mood), 0.0)
	app.pilot.global_position = Vector3(4.0, 0, 5.0)
	if opt.view == "low":
		app.pilot.switch_view()
	await _play(40)
	if opt.what == "cost":
		opt.health = "99999" # As many at the end as at the start.
	_crowd(int(opt.foes))
	await _play(30)
	match opt.what:
		"blow": await _blow()
		"land": await _strip(func() -> void: app.strikes.land(app.pilot.global_position + Vector3(4.0, 0, 3.0), 3.0, Color("ffb648"), float(opt.late)))
		"arm": await _arm()
		"rush": await _rush()
		"cost": await _cost()
	quit()


func _strip(what: Callable, label := "") -> void:
	what.call()
	for i in int(opt.frames) / int(opt.every):
		await _play(int(opt.every) if i else 1)
		await _save("%s%03d" % [label if label else String(opt.name), i])


func _blow() -> void:
	app.weapon.damage = 0.0
	app.pilot.fire_interval = 99.0
	var at: Vector3 = app.pilot.global_position
	if opt.at:
		at += Vector3(float(opt.at.get_slice(",", 0)), 0, float(opt.at.get_slice(",", 1)))
	await _strip(func() -> void: app.strikes.strike(opt.element, at, Vector3(1.0, 0, -0.55)))


## --blows=0: only the normal shots.
func _arm() -> void:
	await _strip(func() -> void:
		for i in int(opt.level):
			app.strikes.arm(opt.element)
			if opt.second:
				app.strikes.arm(opt.second)
		if opt.blows == "0":
			for mine: Dictionary in app.strikes.worn.values():
				mine.wait = 999.0)


func _rush() -> void:
	var here: Vector3 = app.pilot.global_position
	var turn := 0
	for i in int(opt.frames) / int(opt.every):
		if i * int(opt.every) % 20 < int(opt.every):
			app.strikes.strike(ORDER[turn % 5], here + Vector3(dice.randf_range(-6, 6), 0, dice.randf_range(-5, 5)), Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU))
			turn += 1
			_crowd(3, 7.0)
		await _play(int(opt.every))
		await _save("%s%03d" % [opt.name, i])


func _cost() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	app.strikes.harm(get_nodes_in_group(&"mobs").slice(0, 3), 1) # The first number of all takes its time, that is not ours.
	await _play(20)
	var calls := {} # Microseconds in strike() itself, with all that it puts on the stage.
	for blows in [false, true, false, true, false, true]:
		var spent: Array[float] = []
		var drawn: Array[float] = []
		var here: Vector3 = app.pilot.global_position
		var begin := Time.get_ticks_usec()
		for i in 360:
			if blows and i % 20 == 0:
				var before := Time.get_ticks_usec()
				app.strikes.strike(ORDER[i / 20 % 5], here + Vector3(dice.randf_range(-6, 6), 0, dice.randf_range(-5, 5)), Vector3.RIGHT.rotated(Vector3.UP, dice.randf() * TAU), 0.01)
				calls.get_or_add(ORDER[i / 20 % 5], []).append(Time.get_ticks_usec() - before)
			await _play(1)
			var now := Time.get_ticks_usec()
			spent.append((now - begin) * 0.001)
			begin = now
			drawn.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		var worst := spent.find(spent.max())
		spent.sort()
		drawn.sort()
		print("COST blows=%s foes=%d frame median %.2f ms, 95%% %.2f, worst %.2f in picture %d; render median %.2f ms; draw calls %d" % [blows, get_nodes_in_group(&"mobs").size(), spent[180], spent[342], spent[359], worst, drawn[180],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	for element: String in calls:
		calls[element].sort()
		print("COST strike(%s) first or worst %d us, median %d us" % [element, calls[element][-1], calls[element][calls[element].size() / 2]])
