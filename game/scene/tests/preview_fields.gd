extends SceneTree
## Pictures of a battlefield with its crowd, both views, in some rounds. Needs a window.
## godot --path game --resolution 1600x900 --fixed-fps 60 -s res://scene/tests/preview_fields.gd -- <folder> field=1
## Also: rounds=1,5,8,10 ticks=600 mech=馬 name=new_ and empty=1 for the field without enemies.
## rounds=0 is the title.

const Options := preload("res://setup/options.gd")
var app: Node
var folder: String
var opt := {"field": "0", "rounds": "1,5,8,10", "ticks": "600", "mech": "馬", "name": "", "empty": "0"}


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	for arg in OS.get_cmdline_user_args().slice(1):
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _play(ticks: int) -> void:
	for i in ticks:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		if opt.empty == "1":
			for mob in get_nodes_in_group("mobs"):
				mob.free()
		await physics_frame


func _run() -> void:
	seed(411)
	Options.load_once()
	Options.tier = int(opt.field)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = opt.mech
	var rounds: PackedStringArray = opt.rounds.split(",")
	if rounds[0] == "0":
		for i in 90:
			await physics_frame
		await _shot("%sfield%s_title" % [opt.name, opt.field])
		rounds.remove_at(0)
	app.start(app.SIEGE)
	await _play(30)
	for number in rounds:
		while app.run.held < int(number) - 1:
			app.run._physics_process(99)
			while app.siege.step == app.siege.Step.LEVEL:
				app.siege._learn(0)
			app.siege.leave()
		if not app.pilot.wide:
			app.pilot.switch_view()
		await _play(int(opt.ticks))
		await _shot("%sfield%s_r%s_high" % [opt.name, opt.field, number])
		app.pilot.switch_view()
		await _play(70)
		await _shot("%sfield%s_r%s_low" % [opt.name, opt.field, number])
	quit()


func _shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label)
