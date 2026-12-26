extends SceneTree
## 制作名单 and the licences that lie beside the game.
## godot --headless --path game -s res://credits/test_credits.gd
## With `-- write` it first writes licences/godot.txt anew: needed after a change of the engine.
const Licences := preload("res://credits/licences.gd")
const Page := preload("res://credits/page.gd")
const FILE := "res://../licences/godot.txt"

var checks := 0
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = pressed
		root.push_input(event)


func click(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		root.push_input(event, true)


func _test() -> void:
	var path := ProjectSettings.globalize_path(FILE).simplify_path()
	if "write" in OS.get_cmdline_user_args():
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(Licences.godot())
		file.close()
	check(FileAccess.get_file_as_string(path) == Licences.godot(), "licences/godot.txt belongs to another engine, run this with -- write")
	for word: String in ["Godot Engine contributors", "Permission is hereby granted", "FreeType", "HarfBuzz", "Apache License"]:
		check(Licences.godot().contains(word), "the licences of the engine name " + word)
	check(Licences.fonts().contains("SIL OPEN FONT LICENSE") and Licences.fonts().contains("Adobe"), "the licence of the fonts")
	for number in 2: # Windows and macOS.
		var presets := ConfigFile.new()
		presets.load("res://export_presets.cfg")
		check(str(presets.get_value("preset.%d" % number, "include_filter")).contains("fonts/OFL.txt"), "goes into every package")
	var first: String = Page.CREDITS[0][1]
	check(first.begins_with("受汉字机甲题材启发，代码和美术全部独立制作。\n") and first.split("\n")[1].contains("AI 工具"), "the word about AI follows at once")

	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	key(KEY_O)
	var setup: Control = app.menu.setup
	var doors: Control = setup.find_child("制作名单", true, false).get_parent()
	click(doors.PAGE_BUTTON.get_center())
	check(doors.page.is_visible_in_tree() and not doors.page._full, "the button opens the page")
	check(doors.page._text.get_parsed_text().contains("受汉字机甲题材启发") and doors.page._text.get_parsed_text().contains("AI 工具"), "with the credits")
	var before: Dictionary = setup.Options.values.duplicate()
	for code: Key in [KEY_LEFT, KEY_1, KEY_BACKSPACE, KEY_E, KEY_DOWN]:
		key(code)
	check(setup.Options.values == before and app.mode == app.Mode.TITLE, "the pages below hear nothing")
	key(KEY_TAB)
	check(doors.page._full, "Tab turns to the licences")
	for i in 600:
		await process_frame
		if doors.page._text.is_finished():
			break
	check(doors.page._text.get_parsed_text().contains("SIL OPEN FONT LICENSE") and doors.page._text.get_parsed_text().contains("Zstandard"), "all of them")
	key(KEY_END)
	check(doors.page._text.get_v_scroll_bar().value > 1000, "and they scroll")
	click(doors.page.LEAF.get_center())
	check(not doors.page._full, "and back")
	key(KEY_ESCAPE)
	check(not doors.page.visible and setup.visible, "Esc goes back to the settings")
	click(doors.PAGE_BUTTON.get_center())
	click(doors.page.DONE.get_center())
	check(not doors.page.visible and setup.visible, "so does the button")
	click(doors.PAGE_BUTTON.get_center())
	setup.hide()
	setup.open()
	check(not doors.page.visible, "a new visit begins with the settings")
	click(doors.LOG_BUTTON.get_center()) # Opens nothing without a screen.
	check(DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("user://logs")), "the logs are where the button leads")
	app.queue_free()
	await process_frame
	print("Credits checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)
