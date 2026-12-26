extends SceneTree
# Where the time of a picture goes. Plays to a round, freezes one moment and draws it again and again
# without showing it, then once more with each part switched off. Needs a window and a quiet machine.
# godot --path game --fixed-fps 60 -s res://core/tests/pace.gd -- round=10 view=high scale=1.6 off=glow,msaa
# scale 1.6 has the pixels of 2560x1440. shot=<folder> saves a picture of every line. "again" switches
# nothing off: what it saves is the error of the measurement. Without off= all parts are measured.
# field=1 or 2 puts the same crowd on another battlefield (scene/fields.gd).
# A picture that is shown instead waits for the screen, on macOS at least 8.3 ms.
const Horizon := preload("res://core/drive/horizon.gd")
var app: Node
var opt := {"round": "8", "view": "low", "scale": "1", "mech": "馬", "off": "", "shot": "", "repeat": "12", "seed": "411", "field": "0"}

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_measure.call_deferred()

func _play(ticks: int) -> void:
	for i in ticks:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		await physics_frame

func _reach(number: int) -> void:
	if number > 10:
		app.run.endless = true
		app.run.held = number - 2
		app.run.elapsed = app.run.Schedule.ends(number - 1) - 0.01
		app.waves._elapsed = app.run.elapsed - app.run.skipped
	while app.run.held < number - 1:
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()

## Name -> list of [object, property, value while it is off].
func _parts() -> Dictionary:
	var arena: Node = app.arena
	var world: Environment = arena.environment
	var hidden := func(nodes: Array) -> Array:
		return nodes.filter(func(node: Node) -> bool: return node.visible).map(func(node: Node) -> Array: return [node, "visible", false])
	var horizon: Array = arena.get_children().filter(func(node: Node) -> bool: return node.get_script() == Horizon)
	return {
		"again": [],
		"msaa": [[root, "msaa_3d", Viewport.MSAA_DISABLED]],
		"msaa2x": [[root, "msaa_3d", Viewport.MSAA_2X]],
		"glow": [[world, "glow_enabled", false]],
		"fog": [[world, "fog_enabled", false]],
		"shadow": [[arena.evening.key_light, "shadow_enabled", false]],
		"foes": hidden.call(get_nodes_in_group("mobs")),
		"mech": hidden.call([app.chassis]),
		"board": hidden.call([arena._court]),
		"horizon": hidden.call(horizon),
		"hud": hidden.call([app.overlay, app.run]),
		"world": [[root, "disable_3d", true]],
	}

func _middle(values: Array) -> float:
	values.sort()
	return values[values.size() / 2]

func _measure() -> void:
	seed(int(opt.seed))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = opt.mech
	app.start(app.SIEGE)
	if opt.field != "0":
		app.arena.lay(int(opt.field))
		for old in app.arena.get_children().filter(func(node: Node) -> bool: return node.get_script() == Horizon):
			old.free()
		var horizon := Horizon.new()
		app.arena.add_child(horizon)
		horizon.open(app.arena.environment)
	await _play(30)
	_reach(int(opt.round))
	if app.pilot.wide != (opt.view == "high"):
		app.pilot.switch_view()
	await _play(900)
	paused = true
	root.scaling_3d_scale = float(opt.scale)
	await process_frame
	var parts := _parts()
	var names: Array = ["all"] + (Array(opt.off.split(",")) if opt.off else parts.keys())
	var spent := {}
	var asked := {}
	for turn in int(opt.repeat):
		names.shuffle()
		for name: String in names:
			var before := []
			for change: Array in parts.get(name, []):
				before.append(change[0].get(change[1]))
				change[0].set(change[1], change[2])
			for i in 5:
				RenderingServer.force_draw(false)
			var since := Time.get_ticks_usec()
			for i in 20:
				RenderingServer.force_draw(false)
			spent.get_or_add(name, []).append((Time.get_ticks_usec() - since) / 20000.0)
			asked[name] = [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000]
			if opt.shot and turn == 0:
				root.get_texture().get_image().save_png(opt.shot.path_join(name + ".png"))
			for i in before.size():
				parts[name][i][0].set(parts[name][i][1], before[i])
	print("PACE field %s, round %s, %s view, 3D picture at %s, %s, %d enemies" % [opt.field, opt.round, opt.view, opt.scale,
		RenderingServer.get_current_rendering_method(), get_nodes_in_group("mobs").size()])
	var whole := _middle(spent.all)
	for name: String in ["all"] + parts.keys():
		if spent.has(name):
			var time := _middle(spent[name])
			print("%-8s %6.2f ms %4d %%  %4d draw calls %4d k triangles" % [name, time, roundi((time / whole - 1.0) * 100), asked[name][0], asked[name][1]])
	quit()
