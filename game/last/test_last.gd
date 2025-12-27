extends SceneTree
## The siege that waits: written in every break, the same again after a new start, offered on the title, asked about
## once, gone at the end. Damaged and strange files. Whether the game goes on in the same way: tools/play_on.py.
## godot --headless --fixed-fps 60 --path game -s res://last/test_last.gd
const Last := preload("res://last/last.gd")
const Book := preload("res://strokes/book.gd")
const Options := preload("res://setup/options.gd")
const Touch := preload("res://touch/touch.gd")

var checks := 0
var failures := 0
var folder := ""
var app: Node


func _initialize() -> void:
	_test.call_deferred()


func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAILED ", label)


func wait(frames: int) -> void:
	for i in frames:
		await process_frame


func at(ending := "") -> String:
	return folder.path_join(Last.FILE) + ending


func put(text: String, ending := "") -> void:
	var file := FileAccess.open(at(ending), FileAccess.WRITE)
	file.store_string(text)
	file.close()


## As if the game was closed and started again.
func again() -> void:
	Last.slot._loaded = false
	Book._loaded = false
	await title()


func title() -> void:
	paused = false
	change_scene_to_file("res://core/main.tscn")
	await _arrive()


func _arrive() -> void:
	var before := app
	for i in 60:
		await process_frame
		if current_scene and current_scene != before and current_scene.is_node_ready():
			break
	app = current_scene
	app.sfx.muted = true


func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	await wait(2)


func ask() -> Node:
	return app.get_node_or_null("Ask")


func waiting() -> bool:
	return FileAccess.file_exists(at())


## A siege in the shop after round 1.
func play(mech := "馬") -> void:
	app._select_chassis(mech)
	app.start(480)
	await wait(5)
	await skip_round()


func skip_round() -> void:
	app.run.elapsed = app.run.Schedule.ends(app.run.held + 1) - 0.05
	for i in 60:
		await process_frame
		if app.siege.step != app.siege.Step.FIGHT:
			break
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	await wait(2)


func _test() -> void:
	seed(8)
	check(Last.Slot.folder == "user://" and not Last.open() and Last.Slot.folder == "", "a script never touches the file of the player")
	await title()
	await play()
	check(app.siege.step == app.siege.Step.SHOP and Last.look().is_empty(), "nothing is kept then")
	var temp := DirAccess.create_temp("last") # Goes with this variable.
	folder = temp.get_current_dir()
	Last.Slot.folder = folder
	Book.folder = folder
	await _whole()
	for name in temp.get_files():
		if name.begins_with(Book.FILE):
			temp.remove(name)
	await _files()
	await _title()
	await _ends()
	for name in temp.get_files():
		temp.remove(name)
	print("%s: %d checks, %d failures" % ["PASS" if failures == 0 else "FAIL", checks, failures])
	quit(mini(failures, 1))


## Everything is the same after a new start.
func _whole() -> void:
	await again()
	await play("炮")
	check(waiting(), "kept in the shop")
	app.forge.credit(3000)
	app.siege._show()
	app.siege.stall.offers[0] = app.siege.stall._offer("pupil")
	app.siege._buy(0)
	app.siege._lock(1)
	app.siege.stall.offers[2] = app.siege.stall._offer("bolt")
	app.siege._buy(2)
	app.forge.wheel.gain(2, 3)
	app.siege._sell(2, false)
	app.siege._reroll()
	check(app.siege.bag.count("pupil") == 1 and app.siege.bag.count("bolt") == 1, "bought")
	var wallet: int = app.forge.wallet
	var mine: Dictionary = Last.look().duplicate(true)
	await again()
	check(app.mode == app.Mode.TITLE and Last.look().held == 1 and Last.look().mech == "炮", "it waits on the title")
	Book.earn(500) # Practised on the title: for the next siege, not for this one.
	for id: String in Book.Strokes.ids():
		Book.practise(id)
	app._select_chassis("車")
	app._go_on()
	await wait(3)
	check(app.mode == app.Mode.PREP and app.siege.step == app.siege.Step.SHOP and paused, "in the shop again")
	check(app.selected == "炮" and app.rack.glyph == "炮" and app.forge.wallet == wallet and app.siege.bag.count("bolt") == 1, "mech, money and things")
	check(app.arms.held.size() == 1 and app.siege.stall.offers[1].locked, "second weapon and lock")
	var other: Dictionary = Last.State.pack(app)
	for name: String in mine.values:
		for part: String in mine.values[name]:
			if part not in ["notice_time", "_run_id"]:
				check(var_to_str(mine.values[name][part]) == var_to_str(other.values.get(name, {}).get(part)), "%s.%s is the same" % [name, part])
	for part in ["held", "tier", "mech", "rest", "beaten", "main", "tokens", "ticket", "serial"]:
		check(var_to_str(mine[part]) == var_to_str(other[part]), part + " is the same")
	app._close_shop()
	await wait(30)
	check(app.mode == app.Mode.RUNNING and app.run.held == 1 and not paused and Last.look().held == 1, "round 2 is on")
	await skip_round()
	check(app.run.held == 2 and Last.look().held == 2, "and the next break is kept")


func _files() -> void:
	var good := FileAccess.get_file_as_string(at())
	var data: Dictionary = JSON.parse_string(good)
	var text := func(change: Dictionary) -> String: return JSON.stringify(data.merged(change, true))
	var state: Dictionary = bytes_to_var(Marshalls.base64_to_raw(data.state))
	var other := func(change: Callable) -> String:
		var strange: Dictionary = state.duplicate(true)
		change.call(strange)
		var code := Marshalls.raw_to_base64(var_to_bytes(strange))
		return text.call({"state": code, "sum": code.md5_text()})
	var bad := {
		"empty": "",
		"cut": good.left(good.length() / 2),
		"no list": "[1, 2]",
		"older": text.call({"version": 0}),
		"newer": text.call({"version": Last.VERSION + 1}),
		"without a version": good.replace("version", "wersion"),
		"changed": text.call({"state": data.state.replace("A", "B")}),
		"no state": text.call({"state": 5}),
		"nothing in it": other.call(func(strange: Dictionary) -> void: strange.clear()),
		"unknown mech": other.call(func(strange: Dictionary) -> void: strange.mech = "弓"),
		"unknown difficulty": other.call(func(strange: Dictionary) -> void: strange.tier = 9),
		"unknown thing": other.call(func(strange: Dictionary) -> void: strange.values.bag._counts = {"nothing": 1}),
		"unknown card": other.call(func(strange: Dictionary) -> void: strange.values.track._ranks = {"nothing": 1}),
		"unknown goods": other.call(func(strange: Dictionary) -> void: strange.values.stall.offers[0].id = "nothing"),
		"no book of the bag": other.call(func(strange: Dictionary) -> void: strange.values.erase("bag")),
	}
	for name: String in bad:
		put(bad[name])
		DirAccess.remove_absolute(at(".bak"))
		await again()
		check(Last.look().is_empty() and not waiting() and FileAccess.file_exists(folder.path_join("run.old.json")), name + ": put aside")
		check(not app.menu.buttons[app.menu.LAST].visible, name + ": the title is as always")
		put(bad[name])
		put(good, ".bak")
		await again()
		check(Last.look().get("held") == 2, name + ": the one before is there")
	DirAccess.remove_absolute(at())
	put(good, ".bak")
	await again()
	check(Last.look().get("held") == 2, "only the one before")
	# A value that another version had with another meaning, or did not have at all.
	put(other.call(func(strange: Dictionary) -> void:
		strange.values.siege.erase("_warned")
		strange.values.forge.wallet = "many"
		strange.values.forge.nothing = 4))
	await again()
	app._go_on()
	await wait(3)
	check(app.mode == app.Mode.PREP and app.forge.wallet == 0, "what does not fit has the value of a new game")
	put(good)
	await again()


func _title() -> void:
	var menu: Control = app.menu
	check(menu.buttons[menu.LAST].visible and not menu.buttons[menu.LAST].get_rect().intersects(menu.buttons[1].get_rect()), "two buttons on the title")
	await key(KEY_2)
	check(ask() != null and app.mode == app.Mode.TITLE, "a new siege asks")
	await key(KEY_2)
	check(ask() != null, "the same key again is too early")
	await wait(25)
	await key(KEY_ESCAPE)
	check(ask() == null and app.mode == app.Mode.TITLE and waiting(), "back to the title")
	menu.shown_at = -1000
	menu.buttons[1].pressed.emit()
	await wait(2)
	await wait(25)
	for where: Vector2 in [Vector2(800, 520), Vector2(20, 20)]: # Between the buttons, and beside the sheet.
		check(ask() != null, "still asks")
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = where
		click.global_position = where
		root.push_input(click)
		await wait(2)
	check(ask() == null and app.mode == app.Mode.TITLE, "a click beside it closes it")
	app.start(60)
	await wait(3)
	check(app.duration == 60 and waiting(), "a quick game leaves it alone")
	app._action("pause")
	check(app.menu.note == "", "and says nothing about it")
	app._action("menu")
	await _arrive()
	await key(KEY_ENTER)
	check(app.mode == app.Mode.PREP and app.run.held == 2, "Enter goes on")
	app._action("pause")
	check(app.menu.note.contains("第 3 回合"), "the pause says where it goes on")
	app._action("menu")
	await _arrive()
	check(app.mode == app.Mode.TITLE and waiting(), "back to the title from the shop")
	await key(KEY_2)
	await wait(25)
	await key(KEY_ENTER)
	check(app.mode == app.Mode.PREP and app.run.held == 2, "the question goes on too")
	app._close_shop()
	await wait(10)
	app._action("pause")
	app._action("menu")
	await _arrive()
	check(waiting() and Last.look().held == 2, "left in the fight: the shop before it")
	await key(KEY_2)
	await wait(25)
	await key(KEY_2)
	check(app.mode == app.Mode.RUNNING and app.run.held == 0 and not waiting() and not FileAccess.file_exists(at(".bak")), "a new siege, the old one is gone")
	app._action("pause")
	check(app.menu.note.contains("第 1 回合"), "nothing to keep in the first round")
	app._action("menu")
	await _arrive()
	check(not app.menu.buttons[app.menu.LAST].visible, "an empty title")
	await _phone()


func _phone() -> void:
	Touch.on = true
	await play("象")
	app._action("menu")
	await _arrive()
	app.add_child(Touch.new())
	await wait(20)
	var page: Control = app.find_children("*", "Node", true, false).filter(func(node: Node) -> bool: return node is Touch)[0].pages[3]
	check(page.visible and page._boxes.has("last") and page._boxes.has("long") and not page._boxes.last.intersects(page._boxes.long), "both on the phone")
	page._act("long")
	await wait(3)
	var sheet: Control = ask()._sheet
	check(sheet.size.x >= root.get_visible_rect().size.x * 2.9, "nothing beside the question can be pressed")
	check(ask()._doors.values().all(func(door: Button) -> bool: return door.size.y >= 108.0 and root.get_visible_rect().encloses(door.get_global_rect())), "large enough for a finger")
	await wait(25)
	ask()._doors.last.pressed.emit()
	await wait(3)
	check(app.mode == app.Mode.PREP and app.rack.glyph == "象", "goes on")
	Touch.on = false


## It is gone when the siege is over, and one siege brings its ink only once.
func _ends() -> void:
	await again()
	app._go_on()
	await wait(3)
	app._action("pause")
	app._action("retry")
	await _arrive()
	await wait(3)
	check(app.mode != app.Mode.TITLE and app.run.held == 0 and not waiting(), "begun again: gone")
	app._action("menu")
	await _arrive()
	Book.earned = 0
	await play()
	var paid := Book.earned
	check(paid > 0 and Book.game == app.tally.id and Book.given == paid, "the round is paid")
	var id: int = app.tally.id
	var first := Last.look().duplicate(true)
	app._close_shop()
	await wait(5)
	await skip_round()
	var twice := Book.earned
	check(twice > paid and Last.look().values.tally._paid <= twice, "and the next")
	# The page was closed after round 2 was paid, and the file is still the one from before it.
	Last.keep(first)
	await again()
	check(Book.earned == twice and Book.game == id, "the ink is in its own file")
	app._go_on()
	await wait(3)
	app._close_shop()
	await wait(5)
	await skip_round()
	check(app.tally.id == id and Book.earned == twice, "the same round is not paid again")
	app._close_shop()
	await wait(5)
	app.run.invulnerable = 0.0
	app.run.hurt(999)
	await wait(10)
	check(app.mode == app.Mode.RESULT and not waiting() and Last.look().is_empty(), "defeat: gone")
	await title()
	await play()
	app._close_shop()
	await wait(5)
	app.run.win_siege()
	await wait(5)
	check(app.mode == app.Mode.RESULT and not waiting(), "victory: gone")
