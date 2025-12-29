extends SceneTree
## Ends games in the browser as tools/web_board.mjs asks for them, and lets them count for the world board.
## The page leaves one line at a time in `probeDo`: siege <won> <tier> <rounds> <kills> <seconds>, on (without end),
## write|train <won> <stage> <kills> <seconds>, fight (a siege that goes on), title, setup, back,
## tongue (says which language the game speaks), speak <code> (as if the player had chosen it in the game).

const Web := preload("res://web/bridge.gd")
var _busy := false


func _initialize() -> void:
	Web.counts = true
	_open.call_deferred()


func _open() -> void:
	load("res://setup/options.gd").load_once()
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app


func _process(_delta: float) -> bool:
	if not _busy:
		var line: Variant = JavaScriptBridge.eval("(() => { const line = window.probeDo ?? ''; window.probeDo = ''; return line })()")
		if line:
			_do(line.split(" "))
	return false


func _do(words: PackedStringArray) -> void:
	_busy = true
	var app := current_scene
	match words[0]:
		"fight", "siege":
			var options: GDScript = load("res://setup/options.gd")
			options.tier = int(words[2]) if words.size() > 2 else 0
			app.start(app.SIEGE)
			while not app.run:
				await process_frame
			await create_timer(1.0).timeout
			if words[0] == "siege":
				app.deeds.counts = {"chick": 1, "granny": 1, "pecked": 2} # For the strip in the pictures.
				_finish(app.run, words)
		"on":
			app.run.go_on()
			await create_timer(1.0).timeout
			app.run.held = 12
			app.run.kills += 700
			app.run.core_lost = true
			app.run._finish(false)
		"write", "train":
			app._open_trial(words[0])
			while not (current_scene and "rules" in current_scene):
				await process_frame
			app = current_scene
			await create_timer(1.0).timeout
			app.run.number = int(words[2])
			app.run.kills = int(words[3])
			app.run.clock = float(words[4])
			app.run.finish(words[1] == "1")
		"title":
			if "rules" in app:
				app.page.since = 0
				app.page.leave()
			else:
				app._reload(0)
			while not (current_scene and "menu" in current_scene):
				await process_frame
		"setup":
			app.menu.setup.open()
		"back":
			app.menu.setup.hide()
		"tongue":
			print("SPEAKS ", load("res://tongue/say.gd").code)
		"speak":
			load("res://setup/options.gd").choose_tongue(load("res://tongue/say.gd").number(words[1]))
			root.propagate_call("_retell")
			root.propagate_call("queue_redraw")
	_busy = false
	print("DID ", " ".join(words))


func _finish(run: Node, words: PackedStringArray) -> void:
	run.held = int(words[3])
	run.kills = int(words[4])
	run.elapsed = float(words[5])
	run.skipped = 0.0
	if words[1] == "1":
		run.win_siege()
	else:
		run.hurt(999)
