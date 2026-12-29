extends SceneTree
## godot --headless --path game -s res://setup/tests/test_setup.gd
const Options := preload("res://setup/options.gd")
const Relief := preload("res://core/drive/relief.gd")
const Result := preload("res://setup/result.gd")
const Store := preload("res://save/store.gd")
const FOLDER := "user://test_setup"
const FILE := FOLDER + "/settings.json"

var failures := 0
var checks := 0
var heard: Array = []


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


func mouse(at: Vector2, pressed: bool) -> void:
	point(at)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	root.push_input(event, true)


func point(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)


func click(at: Vector2) -> void:
	mouse(at, true)
	mouse(at, false)


## As if the game started with this text in both files.
func start_with(text: String) -> void:
	clear()
	for path: String in [FILE, FOLDER.path_join(Store.PROGRESS)]:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string(text)
		file.close()
	again()


func clear() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	for name in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(name))


func again() -> void:
	Options.values = {}
	Options.best = {}
	Options.higher = {}
	Options._loaded = false
	Options.load_once()


func _test() -> void:
	Options.load_once()
	check(Options.folder == "", "a script never touches the files of the player")
	check(Options.values == Options.DEFAULTS, "defaults")
	Options.folder = FOLDER
	Store.old_home = FOLDER
	_files()
	_records()
	_effects()
	await _page()
	await _main()
	clear()
	DirAccess.remove_absolute(FOLDER)
	print("Setup checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func _files() -> void:
	const NONE := {"車": [0, 0], "馬": [0, 0], "炮": [0, 0], "象": [0, 0]}
	for text: String in ["", "{", "[1,2]", "null", "\u0001", "{\"music\": \"loud\", \"sound\": -5, \"quality\": 9, \"full\": [], \"shake\": null, \"車 round\": 9999, \"tier\": 2}"]:
		start_with(text)
		check(Options.values == Options.DEFAULTS and Options.best == NONE and Options.tier == 0, "a broken file gives the defaults: " + text)
	clear()
	again()
	check(Options.values == Options.DEFAULTS, "no file")
	start_with("{\"music\": 30, \"sound\": 700}")
	check(Options.values.music == 30 and Options.values.sound == 100, "what makes sense is kept")
	start_with("{\"music\": 30, \"piece\": 2, \"車 round\": 7}")
	check(Options.values.music == 30 and not Options.values.has("piece") and Options.best["車"] == [7, 0], "a file from the days when the music could be chosen")
	Options.values = {"music": 0, "sound": 45, "quality": 2, "full": 1, "shake": 0, "numbers": 0, "aim": 1, "tongue": 2}
	Options.best["馬"] = [10, 3]
	Options.save()
	again()
	check(Options.values == {"music": 0, "sound": 45, "quality": 2, "full": 1, "shake": 0, "numbers": 0, "aim": 1, "tongue": 2} and Options.best["馬"] == [10, 3], "saved and loaded")
	check(not FileAccess.file_exists(FILE + ".new"), "nothing is left over")


func _records() -> void:
	start_with("")
	check(Options.record("車") == "尚无纪录", "no record")
	for number in [1, 2, 3]:
		Options.begin_round("車", number)
	check(Options.record("車") == "最远 3 回合", "a round counts as soon as it begins")
	again()
	check(Options.best["車"] == [3, 0], "and is saved")
	check(Options.finish(false) == "「車」新纪录：到达第 3 回合", "the first game")
	Options.begin_round("車", 1)
	check(Options.finish(false) == "「車」到达第 1 回合，最远第 3 回合", "a worse game")
	for number in range(1, 11):
		Options.begin_round("炮", number)
	check(Options.finish(true) == "「炮」第 1 次通关，「困难」已开放", "a win")
	again()
	check(Options.best == {"車": [3, 0], "馬": [0, 0], "炮": [10, 1], "象": [0, 0]} and Options.record("炮") == "通关 1 次", "every mech has its own record")
	check(Options.is_open(1) and not Options.is_open(2) and not Options.choose(2) and Options.tier == 0, "one win opens the second difficulty")
	check(Options.choose(1) and Options.record("炮") == "尚无纪录", "which has records of its own")
	again()
	check(Options.tier == 1, "the choice is saved")
	for number in range(1, 11):
		Options.begin_round("車", number)
	check(Options.finish(true) == "「車」困难第 1 次通关，「炼狱」已开放" and Options.finish(true) == "「車」困难第 2 次通关", "wins on the second")
	Options.begin_round("車", 11)
	Options.begin_round("車", 12)
	check(Options.finish(false) == "「車」困难新纪录：到达第 12 回合" and Options.record("車") == "无尽 12 回合", "endless")
	check(Options.choose(2) and Options.choose(1), "open now")
	again()
	check(Options.higher["車 困难"] == [12, 2] and Options.best["車"] == [3, 0], "and saved apart from the first")
	check(Options.choose(0) and Options.record("車") == "最远 3 回合", "back on the first")


func _effects() -> void:
	start_with("{\"music\": 50, \"sound\": 0, \"quality\": 1}")
	Options.apply(root)
	var music := AudioServer.get_bus_index("Music")
	var sound := AudioServer.get_bus_index("Sound")
	check(music > 0 and sound > 0 and AudioServer.get_bus_send(music) == &"Master", "two buses")
	check(is_equal_approx(AudioServer.get_bus_volume_db(music), linear_to_db(0.5)) and not AudioServer.is_bus_mute(music), "half the music")
	check(AudioServer.is_bus_mute(sound), "0 is silence")
	var count := AudioServer.bus_count
	Options.apply(root)
	check(AudioServer.bus_count == count, "no more buses the second time")
	check(is_equal_approx(root.scaling_3d_scale, 0.8) and root.msaa_3d != Viewport.MSAA_DISABLED, "medium")
	var relief := Relief.new()
	relief.set_process(false)
	root.add_child(relief)
	for i in 200:
		check(not relief.feel(0.05), "a quality chosen by hand stays") if i == 199 else relief.feel(0.05)
	check(Relief.step == 0, "and the automatic learns nothing")
	Options.values.quality = 2
	Options.apply(root)
	check(is_equal_approx(root.scaling_3d_scale, 0.65) and root.msaa_3d == Viewport.MSAA_DISABLED, "low")
	Options.values.quality = -1
	Options.apply(root)
	check(root.scaling_3d_scale == 1.0 and root.msaa_3d == Viewport.MSAA_4X, "automatic starts with the full picture")
	for i in 100:
		relief.feel(0.05)
	check(Relief.step == 1 or Relief.step == 2, "and works again")
	relief.free()
	Relief.step = 0
	Options.apply(root)


func _page() -> void:
	start_with("")
	var page: Control = load("res://setup/panel.gd").new()
	root.add_child(page)
	page.changed.connect(func(what: String) -> void: heard.append(what))
	key(KEY_LEFT)
	check(Options.values.music == 100, "a closed page hears nothing")
	page.open()
	await process_frame
	key(KEY_RIGHT)
	check(Options.values.music == 100 and heard.is_empty(), "not above 100")
	for i in 25:
		key(KEY_LEFT)
	check(Options.values.music == 0, "not below 0")
	check(FileAccess.get_file_as_string(FILE).contains("\"music\": 0"), "saved at once")
	key(KEY_DOWN)
	key(KEY_A)
	check(Options.values.sound == 95, "second row, other keys")
	key(KEY_DOWN)
	key(KEY_RIGHT)
	check(Options.values.quality == 0 and Relief.fixed == 0, "quality by key")
	for i in 3:
		key(KEY_ENTER)
	check(Options.values.quality == -1, "Enter goes around")
	key(KEY_LEFT)
	check(Options.values.quality == -1, "the arrows stop at the end")
	key(KEY_UP)
	key(KEY_UP)
	key(KEY_UP)
	check(page._row == page.ROWS.size() - 1 and page.ROWS[-1].has("door"), "from the first row up to the last, the languages")
	key(KEY_RIGHT)
	check(Options.values.tongue == -1, "the arrows choose no language")
	key(KEY_UP)
	key(KEY_SPACE)
	check(page._row == 6 and Options.values.aim == 1 and heard[-1] == "aim", "the row above it")
	var scale: Vector2 = page.size / page.FRAME
	click(page._choice(5, 0).get_center() * scale)
	click(page._choice(2, 3).get_center() * scale)
	check(Options.values.numbers == 0 and Options.values.quality == 2, "choices by mouse")
	mouse(Vector2(page.TRACK.position.x + 100, page._middle(0)) * scale, true)
	check(Options.values.music == 25, "the volume jumps to the mouse: %d" % Options.values.music)
	point(Vector2(page.TRACK.end.x + 300, page._middle(3)) * scale)
	check(Options.values.music == 100 and Options.values.full == 0, "and follows it, also outside")
	mouse(Vector2(page.TRACK.end.x + 300, page._middle(3)) * scale, false)
	point(Vector2(page.TRACK.position.x, page._middle(0)) * scale)
	check(Options.values.music == 100, "until the button is released")
	click(page.RESET.get_center() * scale)
	check(Options.values == Options.DEFAULTS and heard[-1] == "all", "defaults again")
	click(page.DONE.get_center() * scale)
	check(not page.visible, "done")
	page.open()
	key(KEY_ESCAPE)
	check(not page.visible, "Esc closes")
	page.queue_free()
	await process_frame


## Long words of another language in the bar at the top right, and in a box.
func _fits(menu: Control) -> void:
	var Say := preload("res://tongue/say.gd")
	var Flow := preload("res://setup/flow.gd")
	Say.code = "de"
	Say.table = {"O    设置": "O    Einstellungen", "M    开启声音": "M    Ton einschalten", "退出": "Beenden"}
	menu._retell()
	var bar: Array = [menu.TONGUE, menu.SETUP, 5, 6].map(func(i: int) -> Rect2: return menu._cells[i])
	check(range(3).all(func(i: int) -> bool: return is_equal_approx(bar[i].end.x, bar[i + 1].position.x)) and bar[0].position.x > 700, "the bar grows to the left: %s" % [bar])
	check([menu.TONGUE, menu.SETUP, 5, 6].all(func(i: int) -> bool: return menu._cells[i].encloses(menu.buttons[i].get_rect())), "every button lies on its plate")
	var font := menu.get_theme_default_font()
	for text: String in ["Protokollordner öffnen", "Mitwirkende", "Bringt die Ausgangswerte zurück"]:
		var made: Array = Flow.lay(font, text, 19, 110, 2)
		check(made[1].size() <= 2 and Flow.wide(font, made[1], made[0]) <= 110 and " ".join(made[1]) == text, "it fits: %s" % [made])
	Say.code = "zh"
	Say.table = {}
	menu._retell()
	check(menu.buttons[menu.SETUP].get_rect() == Rect2(1092, 51, 148, 50), "in Chinese all is where it was")


## The page in the real game.
func _main() -> void:
	start_with("{\"shake\": 0, \"sound\": 40, \"tongue\": 0}") # Or it speaks the language of this computer.
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	_fits(app.menu)
	key(KEY_O)
	check(app.menu.setup.visible, "O opens the page on the title")
	for code: Key in [KEY_1, KEY_3, KEY_E, KEY_ENTER, KEY_H]:
		key(code)
	check(app.mode == app.Mode.TITLE and app.selected == "車" and app.menu.setup.visible, "the title hears nothing")
	key(KEY_ESCAPE)
	check(not app.menu.setup.visible, "closed")
	app.start(app.SIEGE)
	key(KEY_O)
	check(not app.menu.setup.visible, "O does nothing during the fight")
	key(KEY_ESCAPE)
	key(KEY_O)
	check(app.mode == app.Mode.PAUSED and app.menu.setup.visible, "O opens it in the pause")
	key(KEY_R)
	key(KEY_ESCAPE)
	check(app.mode == app.Mode.PAUSED and not app.menu.setup.visible, "Esc goes back to the pause")
	if app.has_method("_tuned"):
		_connected(app)
	else:
		print("main.gd does not know the settings yet: volume, camera shake and record are not checked in the game")
	paused = false
	app.queue_free()
	await process_frame


func _connected(app: Node) -> void:
	check(not app.sfx.is_ancestor_of(app.sfx.score) and app.sfx.voices.all(func(voice: Node) -> bool: return voice.bus == &"Sound"), "every player has its bus")
	check(not app.shake.enabled, "no camera shake")
	app.menu.setup._change("shake", 1)
	check(app.shake.enabled, "and again, during a game")
	check(Options.best["車"] == [1, 0], "the first round counts")
	key(KEY_ESCAPE)
	app.run.hurt(99)
	check(app.overlay.get_children().any(func(node: Node) -> bool: return node.get_script() == Result and node._text == "「車」新纪录：到达第 1 回合"), "the report names the record")
