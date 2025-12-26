extends SceneTree
## Plays the browser version by itself and prints where the time goes. tools/web_probe.mjs puts this file next to
## an export, nothing of it is in the published build. Words: play=<seconds> round=<n> view=low|high off=<parts>
const PARTS := ["foes", "scene", "shadows", "hud", "fx"]
var opt := {"play": "20", "round": "1", "view": "high", "off": "", "scale": "1", "msaa": "", "seed": "411", "mech": "馬", "warm": "2", "relief": "1", "tour": "", "tier": "0", "lead": "0", "from": "1", "to": "10"}
var app: Node
var last := 0
var spent := PackedFloat32Array()
var watch := false


func _initialize() -> void:
	for word in OS.get_cmdline_user_args():
		opt[word.get_slice("=", 0)] = word.get_slice("=", 1)
	print("probe %s, %s, screen %s" % [opt, RenderingServer.get_video_adapter_name(), DisplayServer.window_get_size()])
	_play.call_deferred()


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := (now - last) / 1000.0
	last = now
	if watch:
		spent.append(ms)
		if ms > 80.0:
			print("STALL %.0f ms at %.1f s, mobs %d, script %.0f physics %.0f" % [ms, Time.get_ticks_msec() / 1000.0, get_nodes_in_group("mobs").size(),
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	return false


func _wait(seconds: float) -> void:
	await create_timer(seconds, true, false, true).timeout


func _keep_alive() -> void:
	if app and app.run and app.mode != app.Mode.TITLE:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		if app.siege:
			app.siege.keep.repair(99)


## The mech walks in a circle, so that the camera and the crowd move.
func _drive(seconds: float) -> void:
	var until := Time.get_ticks_msec() + seconds * 1000.0
	while Time.get_ticks_msec() < until:
		_keep_alive()
		var turn := Time.get_ticks_msec() / 1500.0
		for move: Array in [["move_left", -cos(turn)], ["move_right", cos(turn)], ["move_up", -sin(turn)], ["move_down", sin(turn)]]:
			if move[1] > 0.35:
				Input.action_press(move[0])
			else:
				Input.action_release(move[0])
		await physics_frame


func _reach(number: int) -> void:
	app.run.endless = number > 10
	while app.run.held < number - 1:
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()


func _report(what: String) -> void:
	var sorted := spent.duplicate()
	sorted.sort()
	var n := sorted.size()
	if n == 0:
		return
	var sum := 0.0
	for ms in sorted:
		sum += ms
	print("TIME %-12s median %.1f  mean %.1f  p90 %.1f  p99 %.1f  worst %.0f ms, over 100 ms: %d, frames %d" % [what, sorted[n / 2], sum / n, sorted[int(n * .9)], sorted[int(n * .99)], sorted[-1],
		Array(sorted).filter(func(ms: float) -> bool: return ms > 100.0).size(), n])
	print("     script %.1f ms, physics %.1f ms, draw calls %d, triangles %dk, objects %d, nodes %d, mobs %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), get_nodes_in_group("mobs").size()])


func _measure(what: String, seconds: float) -> void:
	watch = true
	await _drive(seconds)
	watch = false
	_report(what)
	spent.clear()


func _play() -> void:
	seed(int(opt.seed))
	print("at %.1f s: engine ready" % (Time.get_ticks_msec() / 1000.0))
	var options: GDScript = load("res://setup/options.gd")
	options.load_once()
	options.tier = int(opt.tier)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	await process_frame
	print("at %.1f s: title" % (Time.get_ticks_msec() / 1000.0))
	await _wait(float(opt.warm))
	app.selected = opt.mech
	watch = true
	spent.clear()
	app.start(app.SIEGE)
	print("at %.1f s: start" % (Time.get_ticks_msec() / 1000.0))
	if opt.relief == "1":
		app.add_child(load("res://core/drive/relief.gd").new())
	await _wait(0.5)
	if opt.view == "low" and app.pilot.wide:
		app.pilot.switch_view()
	if opt.scale != "1":
		root.scaling_3d_scale = float(opt.scale)
	if opt.msaa != "":
		root.msaa_3d = int(opt.msaa) as Viewport.MSAA
	if opt.tour:
		await _tour()
		print("DONE")
		return
	for number in opt.round.split(","):
		if int(number) > 1:
			_reach(int(number))
			await _drive(float(opt.lead))
		await _measure("round " + number, float(opt.play))
	for part: String in opt.off.split(",", false):
		var hidden := _switch(part)
		await _drive(1.0)
		await _measure("no " + part, 5.0)
		for undo: Callable in hidden:
			undo.call()
		await _drive(0.5)
	print("DONE")


func _switch(part: String) -> Array[Callable]:
	var undo: Array[Callable] = []
	var hide := func(node: Node) -> void:
		if node.visible:
			node.visible = false
			undo.append(func() -> void: if is_instance_valid(node): node.visible = true)
	match part:
		"foes":
			for mob in get_nodes_in_group("mobs"):
				hide.call(mob)
		"hud":
			for layer in app.find_children("*", "CanvasLayer", true, false):
				hide.call(layer)
		"scene":
			for child in app.arena.get_children():
				if child is VisualInstance3D or (child is Node3D and child not in [app.pilot, app.waves, app.weapon, app.siege]):
					hide.call(child)
		"horizon":
			for child in app.arena.get_children():
				if child.get_script() == load("res://core/drive/horizon.gd"):
					hide.call(child)
		"board":
			hide.call(app.arena.get_node("Chessboard"))
		"lights": # Only the key light stays.
			for light: Light3D in app.arena.find_children("*", "DirectionalLight3D", false, false).slice(1):
				hide.call(light)
		"shadows":
			for light: Light3D in app.find_children("*", "Light3D", true, false):
				if light.shadow_enabled:
					light.shadow_enabled = false
					undo.append(func() -> void: light.shadow_enabled = true)
		"physics":
			app.process_mode = Node.PROCESS_MODE_DISABLED
			undo.append(func() -> void: app.process_mode = Node.PROCESS_MODE_ALWAYS)
		"world":
			root.disable_3d = true
			undo.append(func() -> void: root.disable_3d = false)
		"msaa":
			var was := root.msaa_3d
			root.msaa_3d = Viewport.MSAA_DISABLED
			undo.append(func() -> void: root.msaa_3d = was)
		"half":
			var was := root.scaling_3d_scale
			root.scaling_3d_scale = was * 0.5
			undo.append(func() -> void: root.scaling_3d_scale = was)
		"glow":
			var air: Environment = root.world_3d.environment if root.world_3d.environment else root.world_3d.fallback_environment
			for node: WorldEnvironment in app.find_children("*", "WorldEnvironment", true, false):
				air = node.environment
			if air and air.glow_enabled:
				air.glow_enabled = false
				undo.append(func() -> void: air.glow_enabled = true)
	return undo


## Everything the game can show, so that --record sees all shaders. tour=1: everything, tour=2: only the mech and three rounds.
func _tour() -> void:
	Engine.time_scale = 2.0
	Engine.physics_ticks_per_second = 120
	for number in range(int(opt.from), int(opt.to) + 1):
		if number > 1:
			_reach(number)
		if opt.tour == "2" and number not in [1, 5, 10]:
			continue
		# Another inner resolution can mean other shaders.
		var relief: GDScript = load("res://core/drive/relief.gd")
		relief.step = number % 4
		relief.apply(root)
		await _drive(3.0)
		_everyone()
		match number:
			2, 5:
				for id: String in ["bolt", "moon", "arrow", "recruit", "rattan", "firecracker", "fuse"]:
					app.siege.bag.add(id)
				app.siege._equip()
			3:
				for id: String in app.siege.bag.Catalog.ITEMS if "Catalog" in app.siege.bag else []:
					app.siege.bag.add(id)
				app.siege._equip()
			4, 6, 7, 8, 9:
				app.waves._spawn_rare(["奶奶", "熙", "区", "雨", "鸡"][[4, 6, 7, 8, 9].find(number)])
				for glyph: String in ["車", "馬", "炮", "象"]:
					app.rack.swap(glyph)
					await _drive(2.0)
		await _drive(5.0)
		app.pilot.switch_view()
		_everyone()
		app._action("edict")
		if number % 5 == 0:
			if not is_instance_valid(app.siege.giant):
				app.siege._send_giant()
			await _drive(9.0)
		await _drive(4.0)
		for mob in get_nodes_in_group("mobs"):
			if mob.has_method("take_hit"):
				mob.take_hit(9999)
		await _drive(4.0)
		app.pilot.switch_view()
		print("tour: round %d, %d mobs" % [number, get_nodes_in_group("mobs").size()])
	Engine.time_scale = 1.0
	if opt.to != "10":
		return
	app.run.hp = 1
	app.run.hurt(99)
	await _wait(6.0)


func _everyone() -> void:
	const HEAVY := {"弩": "res://foes/crossbow.gd", "冲": "res://foes/ram.gd", "砲": "res://gunner/gunner.gd"}
	var kinds := ["尸", "刀", "金", "木", "水", "火", "土", "炎", "森"]
	for i in kinds.size():
		app.waves._enlist(kinds[i], app.pilot.global_position + Vector3(cos(i) * 7.0, 0, sin(i) * 6.0), i % 2 == 0)
	for kind: String in HEAVY:
		var foe: Node3D = load(HEAVY[kind]).new()
		app.waves.add_child(foe)
		foe.global_position = Vector3(6.0, 0, 4.0 - 4.0 * HEAVY.keys().find(kind))
		app.waves.add_foe(foe)
		app.pilot.register_foe(foe)
		foe.deploy(1.2, 9)
