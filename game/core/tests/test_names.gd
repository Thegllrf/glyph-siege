extends SceneTree
## The name of the game is the same in the window, in the program file and on the title screen.
## godot --headless --path game -s res://core/tests/test_names.gd

const Names := preload("res://core/names.gd")
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _run() -> void:
	var presets := ConfigFile.new()
	_check(presets.load("res://export_presets.cfg") == OK, "export settings")
	for key in ["application/product_name", "application/file_description"]:
		_check(presets.get_value("preset.0.options", key) == Names.FULL, "%s is %s" % [key, Names.FULL])
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	_check(root.title == Names.FULL, "title of the window, not " + root.title)
	for text: String in app.menu.SPECS:
		_check(text.length() == 4, "four characters fit on the card: " + text)
	app.queue_free()
	await process_frame
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))
