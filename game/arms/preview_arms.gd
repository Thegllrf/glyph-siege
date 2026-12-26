extends SceneTree
## Pictures of the second weapons in a running siege. The folder must exist; the window must not be covered.
## godot --path game --fixed-fps 60 -s res://arms/preview_arms.gd -- folder=<folder> mech=車 arms=雷3月2 view=both round=6
## bag=whetstone,reed adds other items. strip=N saves N pictures in a row, every third frame, instead of one. at=<frames> is the time before the first.
## when=雷 waits until that weapon fires. tokens=0,0,0,20,0 sets the 命格. name= replaces the start of the file names.

var app: Node
var opt := {"folder": "", "mech": "車", "arms": "", "view": "both", "round": "4", "strip": "1", "at": "420", "tokens": "", "seed": "411", "step": "3", "when": "", "name": "", "bag": ""}
const IDS := {"雷": "bolt", "月": "moon", "箭": "arrow"}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		opt[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_go.call_deferred()


func _play(ticks: int) -> void:
	for i in ticks:
		if app.mode == app.Mode.PAUSED:
			app._action("resume")
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		await physics_frame


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(String(opt.folder).path_join(label + ".png"))
	print("saved ", label)


func _go() -> void:
	seed(int(opt.seed))
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.selected = opt.mech
	app.start(app.SIEGE)
	await _play(20)
	while app.run.held < int(opt.round) - 1:
		app.run._physics_process(99)
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app.siege.leave()
	if opt.tokens:
		var held: PackedStringArray = opt.tokens.split(",")
		for i in 5:
			app.forge.wheel.gain(i, int(held[i]))
	var arms := RegEx.create_from_string("(\\D)(\\d)")
	for hit in arms.search_all(opt.arms):
		for i in int(hit.get_string(2)):
			app.siege.bag.add(IDS[hit.get_string(1)])
	for id in opt.bag.split(",", false): # For the growths beside the modules, five of each.
		for i in 5:
			app.siege.bag.add(id)
	await _play(int(opt.at))
	for view: String in ["high", "low"] if opt.view == "both" else [opt.view]:
		if app.pilot.wide != (view == "high"):
			app.pilot.switch_view()
			await _play(60)
		if opt.when:
			var arm: Node = app.arms.find(IDS[opt.when])
			while arm.kick > 0.0:
				await _play(1)
			while arm.kick < 0.9:
				await _play(1)
		for i in int(opt.strip):
			await _save("%s-%s-%02d" % [opt.name if opt.name else "%s-%s" % [opt.mech, opt.arms if opt.arms else "none"], view, i])
			await _play(int(opt.step))
	quit()
