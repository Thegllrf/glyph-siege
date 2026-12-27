extends SceneTree
## The shapes of the eight strokes, the page with mouse and keys, its places on the title and in the report.
## godot --headless --path game -s res://strokes/test_strokes_page.gd
const Strokes := preload("res://strokes/strokes.gd")
const Book := preload("res://strokes/book.gd")
const Ink := preload("res://strokes/ink.gd")
const Page := preload("res://strokes/page.gd")
const Options := preload("res://setup/options.gd")

var checks := 0
var failures := 0
var cues: Array[String] = []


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


## `at` in the frame of 1600 x 900.
func click(at: Vector2) -> void:
	at = at * root.get_visible_rect().size / Page.FRAME
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = at
		root.push_input(event, true)


func state(levels: Array, ink: int) -> void:
	for i in levels.size():
		Book.levels[Strokes.ids()[i]] = levels[i]
	Book.earned = Book.spent() + ink
	Book.plain = false


func _test() -> void:
	Book.load_once()
	Options.load_once()
	_shapes()
	await _page()
	await _title()
	await _report()
	print("Stroke page checks: %d passed, %d failed" % [checks - failures, failures])
	quit(1 if failures else 0)


func _shapes() -> void:
	check(Ink.Shapes.LIST.keys() == Strokes.ids(), "every stroke is drawn, in the order of writing")
	var sheet := Rect2(0, 0, Ink.Shapes.SIZE, Ink.Shapes.SIZE)
	for id: String in Strokes.ids():
		var edge := Ink.edge(id)
		check(edge.size() > 40 and Geometry2D.triangulate_polygon(edge).size() >= (edge.size() - 2) * 3, id + " can be filled")
		check(Array(edge).all(func(point: Vector2) -> bool: return sheet.has_point(point)), id + " lies on the sheet")
		var picture: Texture2D = Ink.Shapes.LIST[id].picture
		var box := Rect2(Ink.Shapes.LIST[id].at, picture.get_size())
		check(Array(edge).all(func(point: Vector2) -> bool: return box.has_point(point)), "the picture holds all of " + id)
		var way := Ink.way(id)
		check(Array(way).any(func(point: Vector2) -> bool: return Ink.at(point) == id), id + " can be clicked")
		for share: float in [0.0, 0.3, 0.7, 1.0]: # Both sides of the brush make up the whole picture.
			var area := 0.0
			for before: bool in [true, false]:
				var part := Ink._side(box, id, share, before)
				for i in part.size():
					area += absf(0.5 * (part[i] - part[0]).cross(part[(i + 1) % part.size()] - part[0]))
			check(absf(area - box.get_area()) < box.get_area() * 0.01, "%s at %.1f" % [id, share])
		check(Ink.at(Page.NAMES[id]) == "", "the name beside %s covers no stroke" % id)
	check(Ink.at(Vector2(20, 20)) == "", "beside all of them")
	check(Page.LEARN.size.y >= 64 and Page.BACK.size.y >= 64 and Page.SWITCH.size.y >= 64 and Page.ALL.size.y >= 64 and Page.DONE.size.y >= 64 and Page.PLATE.y >= 64, "a thumb hits every button")


func _page() -> void:
	var page := Page.new()
	root.add_child(page)
	page.cue.connect(func(id: String) -> void: cues.append(id))
	state([0, 0, 0, 0, 0, 0, 0, 0], 30)
	page.open()
	check(page.visible and page._chosen == "点", "it opens at the first stroke that can be learned")
	key(KEY_ENTER)
	check(Book.level("点") == 1 and Book.ink() == 18 and page._share < 1.0 and cues.back() == "evolve", "Enter practises")
	await process_frame # Every way of drawing runs once, also without a window.
	key(KEY_ENTER)
	check(Book.level("点") == 1 and cues.back() == "hit" and page._no > 0.0, "20 are too many")
	key(KEY_RIGHT)
	check(page._chosen == "横", "one to the right")
	key(KEY_DOWN)
	check(page._chosen == "钩", "and one down")
	key(KEY_BACKSPACE)
	check(cues.back() == "hit" and Book.total() == 1, "nothing to take back there")
	key(KEY_SPACE)
	check(Book.level("钩") == 1 and Book.ink() == 6, "Space practises too")
	key(KEY_B)
	check(Book.plain and Book.active() == 0, "不带加成")
	await process_frame
	key(KEY_B)
	key(KEY_R)
	check(Book.total() == 2 and page._sure, "all of it back: it asks first")
	key(KEY_LEFT)
	key(KEY_R)
	check(Book.total() == 2, "something else in between, and it asks again")
	key(KEY_R)
	check(Book.total() == 0 and Book.ink() == 30, "then the ink is back")

	click(Page.plate(5).get_center())
	check(page._chosen == "长撇", "a click on a plate")
	click(Page.SHEET.position + Vector2(540, 650) * Page.SHEET.size.x / 1000.0)
	check(page._chosen == "竖", "a click on the character")
	click(Page.LEARN.get_center())
	check(Book.level("竖") == 1, "a click on 练一笔")
	click(Page.BACK.get_center())
	check(Book.level("竖") == 0, "a click on 退一层")
	click(Page.SWITCH.get_center())
	check(Book.plain, "a click on the switch")
	click(Page.SWITCH.get_center())
	click(Vector2(10, 10))
	check(page.visible, "a click beside everything does nothing")
	state([1, 1, 1, 1, 1, 1, 1, 0], 12)
	page.open()
	check(page._chosen == "捺", "the missing one is chosen")
	click(Page.LEARN.get_center())
	check(Book.is_whole() and page._stamp == 0.0, "永 is whole, the seal comes down")
	for i in 90:
		page._process(1.0 / 60.0)
	check(page._share == 1.0 and page._stamp == 1.0 and "edict_strike" in cues, "with a blow")
	await process_frame
	state([5, 5, 5, 5, 5, 5, 5, 5], 500)
	page.open()
	await process_frame
	key(KEY_ENTER)
	check(Book.total() == 40, "no more than full")
	click(Page.DONE.get_center())
	check(not page.visible, "a click on 完成")
	page.open()
	key(KEY_ESCAPE)
	check(not page.visible, "Esc closes")
	page.free()


func _open_scene() -> Node:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	return app


func _title() -> void:
	state([0, 0, 0, 0, 0, 0, 0, 0], 12)
	var app := _open_scene()
	await process_frame
	key(KEY_5)
	check(app.menu.strokes.page.visible, "5 opens the page")
	key(KEY_2)
	key(KEY_O)
	key(KEY_E)
	check(app.mode == app.Mode.TITLE and not app.menu.setup.visible and app.selected == "車", "the title hears nothing meanwhile")
	key(KEY_5)
	check(not app.menu.strokes.page.visible, "and 5 closes it")
	click(app.menu.strokes.BOX.get_center())
	check(app.menu.strokes.page.visible, "a click on the plate")
	click(app.menu.buttons[1].get_rect().get_center())
	check(app.mode == app.Mode.TITLE, "nothing below can be clicked")
	key(KEY_ESCAPE)
	await process_frame
	app.start(60)
	app._action("pause")
	check(app.menu.visible and not app.menu.strokes.visible, "not in the pause: a game keeps what it began with")
	key(KEY_5)
	check(not app.menu.strokes.page.visible, "nor with the key")
	await _close(app)


func _close(app: Node) -> void:
	paused = false
	app.free()
	await process_frame


func _report() -> void:
	state([0, 0, 0, 0, 0, 0, 0, 0], 12)
	var app := _open_scene()
	app.start(app.SIEGE)
	await process_frame
	app.run.win_siege()
	var slips: Array = app.overlay.find_children("Slip", "", true, false)
	check(slips.size() == 1 and get_nodes_in_group("report").size() == 1, "one slip, and it belongs to the report")
	var slip: Control = slips[0]
	for i in 200:
		await process_frame
	check(slip.get_parent().modulate.a == 1.0, "it comes with the report")
	key(KEY_5)
	check(slip.page.visible, "5 opens the page")
	key(KEY_ENTER)
	check(app.mode == app.Mode.RESULT and Book.total() == 1, "Enter practises there and starts no game")
	click(app.run.get_node("HUD")._replay.get_global_rect().get_center() * Page.FRAME / root.get_visible_rect().size)
	key(KEY_E)
	key(KEY_ESCAPE)
	check(not slip.page.visible and app.mode == app.Mode.RESULT, "Esc closes the page and not the report")
	click(slip.DOOR.get_center())
	check(slip.page.visible, "a click on the slip")
	key(KEY_ESCAPE)
	key(KEY_E)
	await process_frame
	check(app.mode == app.Mode.PREP and not app.run.finished and app.overlay.find_children("Slip", "", true, false).is_empty(), "then the endless rounds go on, and the slip is gone")
	await _close(app)

	app = _open_scene()
	app.start(60)
	await process_frame
	app.run.hurt(99)
	check(app.overlay.find_children("Slip", "", true, false).size() == 1, "the quick game has one too")
	await _close(app)
	app = _open_scene()
	app.start(30)
	await process_frame
	app.run.hurt(99)
	check(app.overlay.find_children("Slip", "", true, false).is_empty(), "the drill has none")
	await _close(app)

	var spelling: Node = load("res://zaozi/zaozi.tscn").instantiate()
	root.add_child(spelling)
	current_scene = spelling
	var ink := Book.earned
	spelling.game.wins = 4
	spelling.game.losses = 5
	spelling._after()
	check(Book.earned == ink + 12 and spelling.finish.ink == 12, "造字 brings ink")
	await process_frame
	spelling.free()
	state([0, 0, 0, 0, 0, 0, 0, 0], 0)
